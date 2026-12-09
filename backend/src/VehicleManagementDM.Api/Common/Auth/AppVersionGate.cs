using System.Collections.Concurrent;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Common.Auth;

/// <summary>
/// Minimum app versions (D-058): each app sends its installed version in <c>X-App-Version</c>; an app older than
/// the minimum an admin set for it gets <c>426 UPDATE_REQUIRED</c> on every request and at sign-in. The app is
/// identified by the signed-in role (the guard app only signs in guards, the admin app only admins), so APKs that
/// were handed out before this check existed are covered too. The minimums are read from the settings row and
/// cached briefly; saving the settings refreshes the cache at once.
/// </summary>
public sealed class AppVersionGate(IServiceScopeFactory scopeFactory, TimeProvider timeProvider, ILogger<AppVersionGate> logger)
{
    public const string Header = "X-App-Version";
    private static readonly TimeSpan CacheFor = TimeSpan.FromSeconds(60);

    /// <summary>How stale "last seen" may get: the row is rewritten at most this often per person while the version stays the same.</summary>
    public static readonly TimeSpan SeenEvery = TimeSpan.FromMinutes(5);

    private readonly SemaphoreSlim _lock = new(1, 1);
    private readonly ConcurrentDictionary<int, (string Version, DateTime WrittenAtUtc)> _recorded = new();
    private (Version? Guard, Version? Admin)? _minimums;
    private DateTimeOffset _loadedAt;

    /// <summary>"1.0.2", "1.0.2-local" or "1.0.2+2003" → 1.0.2; anything else → null.</summary>
    public static Version? Parse(string? value)
    {
        var text = value?.Trim() ?? string.Empty;
        var end = text.IndexOfAny(['-', '+', ' ']);
        if (end >= 0)
        {
            text = text[..end];
        }

        return Version.TryParse(text, out var version) ? Normalize(version) : null;
    }

    /// <summary>Throws 426 UPDATE_REQUIRED when <paramref name="clientVersion"/> is below the minimum for the role.</summary>
    public async Task EnsureSupportedAsync(UserRole role, string? clientVersion, CancellationToken cancellationToken)
    {
        var (guard, admin) = await GetMinimumsAsync(cancellationToken);
        var minimum = role == UserRole.Admin ? admin : guard;
        if (minimum is null)
        {
            return;
        }

        var version = Parse(clientVersion);
        if (version is null || version < minimum)
        {
            var app = role == UserRole.Admin ? "DM Admin" : "DM Guard";
            throw new AppException(
                StatusCodes.Status426UpgradeRequired,
                ErrorCodes.UpdateRequired,
                "Update required",
                $"This version of {app} ({(version is null ? "unknown" : Format(version))}) is no longer supported. " +
                $"Install version {Format(minimum)} or newer from your admin.");
        }
    }

    /// <summary>
    /// Remembers the version a person's app reported and when (UserAppVersions): admins pick minimums from versions in
    /// use, and profiles show "last seen". Writes when the version differs from the last one this server process wrote,
    /// or when that write is older than <see cref="SeenEvery"/>, so "last seen" is at most that stale. One request per
    /// person claims each write (the apps send several at once), and a failed write never fails the request: it is
    /// logged and retried by a later request.
    /// </summary>
    public async Task RecordAsync(int userId, string? clientVersion, CancellationToken cancellationToken)
    {
        if (Parse(clientVersion) is not { } parsed)
        {
            return;
        }

        var version = Format(parsed);
        var now = timeProvider.GetUtcNow().UtcDateTime;
        var claim = (version, now);
        var claimed = _recorded.TryGetValue(userId, out var known)
            ? (known.Version != version || now - known.WrittenAtUtc >= SeenEvery) && _recorded.TryUpdate(userId, claim, known)
            : _recorded.TryAdd(userId, claim);
        if (!claimed)
        {
            return; // written recently, or another request of this person is writing it now
        }

        var written = false;
        try
        {
            await WriteAsync(userId, version, now, cancellationToken);
            written = true;
        }
        catch (Exception exception) when (exception is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
        {
            logger.LogWarning(exception, "Could not record app version {Version} for user {UserId}", version, userId);
        }
        finally
        {
            if (!written)
            {
                _recorded.TryRemove(KeyValuePair.Create(userId, claim)); // let the next request try again
            }
        }
    }

    private async Task WriteAsync(int userId, string version, DateTime now, CancellationToken cancellationToken)
    {
        await using var scope = scopeFactory.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var updated = await db.UserAppVersions.Where(v => v.UserId == userId)
            .ExecuteUpdateAsync(s => s.SetProperty(v => v.Version, version).SetProperty(v => v.SeenAtUtc, now), cancellationToken);
        if (updated == 0)
        {
            db.UserAppVersions.Add(new UserAppVersion { UserId = userId, Version = version, SeenAtUtc = now });
            try
            {
                await db.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException)
            {
                // Another server process inserted it first; its row is as fresh as this one.
            }
        }
    }

    /// <summary>Call after the settings change so the new minimums apply immediately.</summary>
    public void Invalidate() => _minimums = null;

    public static string Format(Version version) => $"{version.Major}.{version.Minor}.{Math.Max(version.Build, 0)}";

    private static Version Normalize(Version v) => new(v.Major, v.Minor, Math.Max(v.Build, 0));

    private async Task<(Version? Guard, Version? Admin)> GetMinimumsAsync(CancellationToken cancellationToken)
    {
        if (_minimums is { } cached && timeProvider.GetUtcNow() - _loadedAt < CacheFor)
        {
            return cached;
        }

        await _lock.WaitAsync(cancellationToken);
        try
        {
            if (_minimums is { } fresh && timeProvider.GetUtcNow() - _loadedAt < CacheFor)
            {
                return fresh;
            }

            await using var scope = scopeFactory.CreateAsyncScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var settings = await db.AppSettings.AsNoTracking()
                .Where(s => s.Id == AppSetting.SingletonId)
                .Select(s => new { s.MinGuardAppVersion, s.MinAdminAppVersion })
                .SingleAsync(cancellationToken);
            var loaded = (Parse(settings.MinGuardAppVersion), Parse(settings.MinAdminAppVersion));
            _minimums = loaded;
            _loadedAt = timeProvider.GetUtcNow();
            return loaded;
        }
        finally
        {
            _lock.Release();
        }
    }
}

/// <summary>
/// Applies <see cref="AppVersionGate"/> to signed-in API requests. Files (images load without the header),
/// health, sign-out and removing the phone's push token stay open so an outdated app can still show pictures and
/// let the person sign out.
/// </summary>
public sealed class AppVersionMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext context, AppVersionGate gate)
    {
        var path = context.Request.Path;
        if (context.User.Identity?.IsAuthenticated == true
            && path.StartsWithSegments("/api/v1")
            && !path.StartsWithSegments("/api/v1/files")
            && !path.StartsWithSegments("/api/v1/auth/logout")
            && !(HttpMethods.IsDelete(context.Request.Method) && path.StartsWithSegments("/api/v1/devices/push-token")))
        {
            var role = context.User.IsInRole(Roles.Admin) ? UserRole.Admin : UserRole.Guard;
            var version = context.Request.Headers[AppVersionGate.Header].ToString();
            await gate.EnsureSupportedAsync(role, version, context.RequestAborted);
            await gate.RecordAsync(context.User.GetUserId(), version, context.RequestAborted);
        }

        await next(context);
    }
}
