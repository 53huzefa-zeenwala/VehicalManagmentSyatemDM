using System.Threading.Channels;
using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using VehicleManagementDM.Api.Data;
using Entities = VehicleManagementDM.Api.Domain.Entities;

namespace VehicleManagementDM.Api.Features.Notifications;

/// <summary>Firebase settings (D-061). The service-account key file lives only on the server.</summary>
public sealed class FirebaseOptions
{
    public const string Section = "Firebase";

    /// <summary>Full path of the Firebase service-account JSON key. Empty = push off (in-app list only).</summary>
    public string? ServiceAccountKeyPath { get; set; }
}

/// <summary>One push for one person, copied from a saved <see cref="Entities.Notification"/>.</summary>
public sealed record PushMessage(
    int UserId, long NotificationId, string Type, string Title, string Body, string? TargetType, int? TargetId, DateTime CreatedAtUtc);

/// <summary>The outcome of sending to one token.</summary>
public enum PushResult
{
    Sent,

    /// <summary>The app was uninstalled, its data cleared, or the token replaced: delete the token.</summary>
    InvalidToken,

    /// <summary>Anything else (Firebase busy, network); the token is kept.</summary>
    Failed,
}

/// <summary>Sends to Firebase Cloud Messaging. Replaced in tests.</summary>
public interface IPushTransport
{
    bool IsEnabled { get; }

    /// <summary>Sends each (token, message) pair; returns one result per pair, in order.</summary>
    Task<IReadOnlyList<PushResult>> SendAsync(IReadOnlyList<(string Token, PushMessage Message)> pushes, CancellationToken cancellationToken);
}

/// <summary>
/// Hands notifications to <see cref="PushDispatcher"/> without waiting for Firebase, so a slow or failing push never
/// delays or breaks the request that created them. Pushes still queued when the API stops are lost; the in-app list
/// keeps every notification.
/// </summary>
public sealed class QueuedPushSender(ILogger<QueuedPushSender> logger) : IPushSender
{
    private readonly Channel<PushMessage> _queue = Channel.CreateBounded<PushMessage>(
        new BoundedChannelOptions(10_000) { FullMode = BoundedChannelFullMode.DropWrite, SingleReader = true });

    public ChannelReader<PushMessage> Reader => _queue.Reader;

    public Task SendAsync(IReadOnlyCollection<Entities.Notification> notifications, CancellationToken cancellationToken)
    {
        foreach (var n in notifications)
        {
            var message = new PushMessage(n.UserId, n.Id, n.Type.ToString(), n.Title, n.Body, n.TargetType, n.TargetId, n.CreatedAtUtc);
            if (!_queue.Writer.TryWrite(message))
            {
                logger.LogWarning("Push queue is full; notification {NotificationId} stays in the in-app list only", n.Id);
            }
        }

        return Task.CompletedTask;
    }
}

/// <summary>Sends queued pushes to every phone of each recipient and deletes tokens Firebase no longer accepts.</summary>
public sealed class PushDispatcher(
    QueuedPushSender queue,
    IPushTransport transport,
    IServiceScopeFactory scopeFactory,
    ILogger<PushDispatcher> logger) : BackgroundService
{
    /// <summary>Firebase accepts up to 500 messages per batch.</summary>
    private const int BatchSize = 500;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var batch = new List<PushMessage>();
        while (await queue.Reader.WaitToReadAsync(stoppingToken))
        {
            batch.Clear();
            while (batch.Count < BatchSize && queue.Reader.TryRead(out var message))
            {
                batch.Add(message);
            }

            if (!transport.IsEnabled)
            {
                continue;
            }

            try
            {
                await SendBatchAsync(batch, stoppingToken);
            }
            catch (Exception exception) when (exception is not OperationCanceledException || !stoppingToken.IsCancellationRequested)
            {
                logger.LogError(exception, "Sending {Count} push notification(s) failed", batch.Count);
            }
        }
    }

    /// <summary>Sends one batch now. Public for tests.</summary>
    public async Task SendBatchAsync(IReadOnlyList<PushMessage> batch, CancellationToken cancellationToken)
    {
        await using var scope = scopeFactory.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var userIds = batch.Select(m => m.UserId).Distinct().ToList();
        var tokens = await db.DeviceTokens.AsNoTracking()
            .Where(t => userIds.Contains(t.UserId) && t.User!.IsActive)
            .Select(t => new { t.UserId, t.Token })
            .ToListAsync(cancellationToken);
        var byUser = tokens.ToLookup(t => t.UserId, t => t.Token);
        var pushes = batch.SelectMany(m => byUser[m.UserId].Select(token => (Token: token, Message: m))).ToList();
        if (pushes.Count == 0)
        {
            return;
        }

        var invalid = new HashSet<string>();
        foreach (var chunk in pushes.Chunk(BatchSize))
        {
            var results = await transport.SendAsync(chunk, cancellationToken);
            for (var i = 0; i < chunk.Length; i++)
            {
                if (results[i] == PushResult.InvalidToken)
                {
                    invalid.Add(chunk[i].Token);
                }
            }

            var failed = results.Count(r => r == PushResult.Failed);
            if (failed > 0)
            {
                logger.LogWarning("{Failed} of {Count} push notification(s) could not be delivered to Firebase", failed, chunk.Length);
            }
        }

        if (invalid.Count > 0)
        {
            await db.DeviceTokens.Where(t => invalid.Contains(t.Token)).ExecuteDeleteAsync(cancellationToken);
            logger.LogInformation("Removed {Count} device token(s) Firebase no longer accepts", invalid.Count);
        }
    }
}

/// <summary>Used when no service-account key is configured: push is off, the in-app list still works.</summary>
public sealed class DisabledPushTransport : IPushTransport
{
    public bool IsEnabled => false;

    public Task<IReadOnlyList<PushResult>> SendAsync(IReadOnlyList<(string Token, PushMessage Message)> pushes, CancellationToken cancellationToken) =>
        Task.FromResult<IReadOnlyList<PushResult>>(pushes.Select(_ => PushResult.Failed).ToList());
}

/// <summary>Firebase Cloud Messaging through the Firebase Admin SDK, authenticated with the service-account key.</summary>
public sealed class FirebasePushTransport : IPushTransport
{
    /// <summary>The Android channel both apps create (high importance: shows a banner and makes a sound).</summary>
    public const string AndroidChannelId = "dm_alerts";

    private readonly FirebaseMessaging _messaging;

    public FirebasePushTransport(string serviceAccountKeyPath)
    {
        var credential = CredentialFactory.FromFile<ServiceAccountCredential>(serviceAccountKeyPath).ToGoogleCredential();
        var app = FirebaseApp.GetInstance("dm-push") ?? FirebaseApp.Create(new AppOptions { Credential = credential }, "dm-push");
        _messaging = FirebaseMessaging.GetMessaging(app);
    }

    public bool IsEnabled => true;

    public async Task<IReadOnlyList<PushResult>> SendAsync(IReadOnlyList<(string Token, PushMessage Message)> pushes, CancellationToken cancellationToken)
    {
        var response = await _messaging.SendEachAsync(pushes.Select(p => ToFirebase(p.Token, p.Message)), cancellationToken);
        return response.Responses.Select(r => r.IsSuccess
            ? PushResult.Sent
            : r.Exception?.MessagingErrorCode is MessagingErrorCode.Unregistered or MessagingErrorCode.SenderIdMismatch
                ? PushResult.InvalidToken
                : PushResult.Failed).ToList();
    }

    /// <summary>The FCM message for one phone. Public for tests.</summary>
    public static Message ToFirebase(string token, PushMessage message)
    {
        var data = new Dictionary<string, string>
        {
            ["notificationId"] = message.NotificationId.ToString(System.Globalization.CultureInfo.InvariantCulture),
            ["type"] = message.Type,
            // Lets the app ignore a tapped notice meant for someone else who used this phone before.
            ["userId"] = message.UserId.ToString(System.Globalization.CultureInfo.InvariantCulture),
        };
        if (message.TargetType is not null && message.TargetId is not null)
        {
            data["targetType"] = message.TargetType;
            data["targetId"] = message.TargetId.Value.ToString(System.Globalization.CultureInfo.InvariantCulture);
        }

        return new Message
        {
            // The apps send FCM registration tokens (firebase_messaging getToken), which Firebase still addresses
            // through Token; the SDK's newer Fid targets Firebase installation IDs.
#pragma warning disable CS0618
            Token = token,
#pragma warning restore CS0618
            Notification = new FirebaseAdmin.Messaging.Notification { Title = message.Title, Body = message.Body },
            Data = data,
            Android = new AndroidConfig
            {
                Priority = Priority.High,
                // Reminders repeat every 30 min; an older one is no use after a day offline.
                TimeToLive = TimeSpan.FromDays(1),
                Notification = new AndroidNotification
                {
                    ChannelId = AndroidChannelId,
                    Tag = $"n{message.NotificationId}",
                    // Required: the SDK otherwise sends DateTime.MinValue, and Android shows and sorts the notice as
                    // year 0001. The notification's own time also keeps a late delivery in its real place.
                    EventTimestamp = DateTime.SpecifyKind(message.CreatedAtUtc, DateTimeKind.Utc),
                },
            },
        };
    }
}

public static class PushServiceCollectionExtensions
{
    /// <summary>Push through Firebase when <c>Firebase:ServiceAccountKeyPath</c> points to a key file; otherwise off.</summary>
    public static IServiceCollection AddPush(this IServiceCollection services, IConfiguration configuration)
    {
        services.Configure<FirebaseOptions>(configuration.GetSection(FirebaseOptions.Section));
        services.AddSingleton<QueuedPushSender>();
        services.AddSingleton<IPushSender>(sp => sp.GetRequiredService<QueuedPushSender>());
        services.AddSingleton<IPushTransport>(sp =>
        {
            var path = sp.GetRequiredService<IOptions<FirebaseOptions>>().Value.ServiceAccountKeyPath;
            var logger = sp.GetRequiredService<ILoggerFactory>().CreateLogger("Push");
            if (string.IsNullOrWhiteSpace(path))
            {
                logger.LogWarning("Firebase:ServiceAccountKeyPath is not set: push notifications are off (in-app list only)");
                return new DisabledPushTransport();
            }

            if (!File.Exists(path))
            {
                logger.LogError("Firebase service-account key not found (or not readable by the app pool) at {Path}: push notifications are off", path);
                return new DisabledPushTransport();
            }

            try
            {
                return new FirebasePushTransport(path);
            }
            catch (Exception exception)
            {
                // A damaged or wrong key file must not stop the API: push is a convenience, the in-app list is the record.
                logger.LogError(exception, "Firebase service-account key at {Path} could not be used: push notifications are off", path);
                return new DisabledPushTransport();
            }
        });
        services.AddHostedService(sp => sp.GetRequiredService<PushDispatcher>());
        services.AddSingleton<PushDispatcher>();
        return services;
    }
}
