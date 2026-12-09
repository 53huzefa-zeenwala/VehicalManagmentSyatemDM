using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Database;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Logging;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Notifications;

namespace VehicleManagementDM.Api.BackgroundJobs;

/// <summary>
/// Overdue trip reminders (TRP-06): the first at the end of the GST day the trip started (00:00 GST, D-069), then every
/// 30 minutes, to every active admin (D-072), as in-app notifications, pushes and a reminder log (D-039, D-061).
/// Runs every minute. A conditional update makes each reminder go out once, even if two runs overlap.
/// </summary>
public sealed class ReminderJob(
    IServiceScopeFactory scopeFactory,
    DatabaseReadiness readiness,
    ErrorLogWriter errorLogWriter,
    TimeProvider timeProvider,
    ILogger<ReminderJob> logger) : BackgroundService
{
    private const int BatchSize = 200;
    private static readonly TimeSpan Interval = TimeSpan.FromMinutes(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            await readiness.WaitAsync(stoppingToken);
            using var timer = new PeriodicTimer(Interval, timeProvider);
            do
            {
                await RunOnceAsync(stoppingToken);
            }
            while (await timer.WaitForNextTickAsync(stoppingToken));
        }
        catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
        {
            // Shutting down.
        }
    }

    internal async Task RunOnceAsync(CancellationToken cancellationToken)
    {
        try
        {
            await using var scope = scopeFactory.CreateAsyncScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var notifications = scope.ServiceProvider.GetRequiredService<NotificationService>();
            var now = timeProvider.GetUtcNow().UtcDateTime;
            var repeat = TimeSpan.FromMinutes(await db.AppSettings.Select(s => s.ReminderRepeatMinutes).SingleAsync(cancellationToken));
            var adminIds = await notifications.ActiveAdminIdsAsync(cancellationToken);
            var sent = new List<Notification>();

            var trips = await db.Trips.AsNoTracking()
                .Where(t => t.Status == TripStatus.Active && t.NextReminderAtUtc <= now)
                .OrderBy(t => t.NextReminderAtUtc)
                .Take(BatchSize)
                .Select(t => new { t.Id, t.NextReminderAtUtc, t.ReminderCount, t.StartedAtUtc, t.Vehicle.RegistrationNumber, OriginLot = t.OriginLot.Name, Guard = t.StartedBy.FullName })
                .ToListAsync(cancellationToken);
            foreach (var trip in trips)
            {
                var next = NextDue(trip.NextReminderAtUtc!.Value, repeat, now);
                var number = trip.ReminderCount + 1;

                // Under the trip's lock, like every trip action, so an admin or guard ending the trip never meets a changed row.
                int claimed;
                await using (var transaction = await db.Database.BeginTransactionAsync(cancellationToken))
                {
                    await db.LockAsync(cancellationToken, AppLocks.Trip(trip.Id));
                    claimed = await db.Trips
                        .Where(t => t.Id == trip.Id && t.Status == TripStatus.Active && t.NextReminderAtUtc == trip.NextReminderAtUtc)
                        .ExecuteUpdateAsync(s => s.SetProperty(t => t.ReminderCount, number).SetProperty(t => t.NextReminderAtUtc, next), cancellationToken);
                    await transaction.CommitAsync(cancellationToken);
                }

                if (claimed == 0)
                {
                    continue; // ended meanwhile, or another run took it
                }

                db.ReminderLogs.AddRange(adminIds
                    .Select(userId => new ReminderLog { TripId = trip.Id, RecipientUserId = userId, ReminderNumber = number, SentAtUtc = now }));
                sent.AddRange(notifications.Add(adminIds, NotificationType.TripOverdue,
                    $"Overdue trip: {trip.RegistrationNumber}",
                    $"{trip.RegistrationNumber} has been out for {Duration(now - trip.StartedAtUtc)} since {trip.Guard} sent it out of {trip.OriginLot} (reminder {number}).",
                    "Trip", trip.Id));
            }

            if (sent.Count > 0 || db.ChangeTracker.HasChanges())
            {
                await db.SaveChangesAsync(cancellationToken);
                await notifications.PushAsync(sent, cancellationToken);
                logger.LogInformation("Reminders sent for {Trips} trip(s)", trips.Count);
            }
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            await errorLogWriter.WriteAsync(
                new ErrorLog
                {
                    AtUtc = timeProvider.GetUtcNow().UtcDateTime,
                    TraceId = "job:reminders",
                    Level = "Error",
                    StatusCode = StatusCodes.Status500InternalServerError,
                    Code = ErrorCodes.InternalError,
                    ExceptionType = exception.GetType().FullName,
                    Message = exception.Message,
                    StackTrace = exception.StackTrace,
                    InnerException = exception.InnerException?.ToString(),
                },
                exception);
        }
    }

    /// <summary>Next due time on the 30-minute cadence, skipping slots missed while the server was down.</summary>
    private static DateTime NextDue(DateTime due, TimeSpan repeat, DateTime now)
    {
        var next = due + repeat;
        while (next <= now)
        {
            next += repeat;
        }

        return next;
    }

    private static string Duration(TimeSpan span) =>
        span.TotalHours >= 1 ? $"{(int)span.TotalHours} h {span.Minutes} min" : $"{Math.Max(span.Minutes, 0)} min";
}
