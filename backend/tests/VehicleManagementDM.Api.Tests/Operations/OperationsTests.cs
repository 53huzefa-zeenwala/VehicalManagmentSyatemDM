using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using VehicleManagementDM.Api.BackgroundJobs;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Reports;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;
using NotificationType = VehicleManagementDM.Api.Domain.Enums.NotificationType;

namespace VehicleManagementDM.Api.Tests.Operations;

/// <summary>Reminders, notifications, dashboard, reports and the audit log (TRP-06, NTF, RPT, AUD).</summary>
[Collection(ApiCollection.Name)]
public sealed class OperationsTests(ApiFactory factory)
{
    [Fact]
    public async Task Due_trip_reminder_notifies_admins_only_and_is_logged_once()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == trip.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.NextReminderAtUtc, DateTime.UtcNow.AddMinutes(-1))));

        var job = factory.Services.GetServices<IHostedService>().OfType<ReminderJob>().Single();
        await job.RunOnceAsync(CancellationToken.None);
        await job.RunOnceAsync(CancellationToken.None); // the second run must not send it again

        var guardInbox = await ApiAssert.OkAsync<NotificationPage>(await world.Guard.GetAsync("/api/v1/notifications?pageSize=100"));
        Assert.DoesNotContain(guardInbox.Items, n => n.TargetId == trip.Id); // overdue reminders go to admins only (D-072)
        var adminInbox = await ApiAssert.OkAsync<NotificationPage>(await world.Admin.GetAsync("/api/v1/notifications?pageSize=100"));
        Assert.Single(adminInbox.Items, n => n.Type == NotificationType.TripOverdue && n.TargetId == trip.Id);

        var detail = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal([1], detail.Reminders.Select(r => r.Number));
        Assert.True(detail.IsOverdue);
        Assert.True(detail.NextReminderAtUtc > DateTime.UtcNow.AddMinutes(25)); // next one in about 30 minutes
        Assert.Empty((await ApiAssert.OkAsync<TripDetailResponse>(await world.Guard.GetAsync($"/api/v1/trips/{trip.Id}"))).Reminders);
    }

    [Fact]
    public async Task Notifications_can_be_marked_read_one_by_one_or_all_at_once()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        (await world.Admin.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/admin-end", new { note = "Guard forgot to scan it in" })).EnsureSuccessStatusCode();
        var (_, otherGuard) = await world.AnotherGuardAsync();

        var inbox = await ApiAssert.OkAsync<NotificationPage>(await world.Guard.GetAsync("/api/v1/notifications?pageSize=100"));
        var ended = Assert.Single(inbox.Items, n => n.Type == NotificationType.TripEndedByAdmin && n.TargetId == trip.Id);
        Assert.Contains("Guard forgot to scan it in", ended.Body);

        Assert.Equal(HttpStatusCode.NoContent, (await world.Guard.PostAsync($"/api/v1/notifications/{ended.Id}/read", null)).StatusCode);
        var afterOne = await ApiAssert.OkAsync<NotificationPage>(await world.Guard.GetAsync("/api/v1/notifications?pageSize=100"));
        Assert.NotNull(afterOne.Items.Single(n => n.Id == ended.Id).ReadAtUtc);

        Assert.Equal(HttpStatusCode.NoContent, (await world.Guard.PostAsync("/api/v1/notifications/read-all", null)).StatusCode);
        Assert.Equal(0, (await ApiAssert.OkAsync<NotificationPage>(await world.Guard.GetAsync("/api/v1/notifications"))).UnreadCount);
        await ApiAssert.ErrorAsync(await otherGuard.PostAsync($"/api/v1/notifications/{ended.Id}/read", null), HttpStatusCode.NotFound, ErrorCodes.NotFound);
    }

    [Fact]
    public async Task Dashboard_shows_live_counts_and_what_needs_attention()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == trip.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.NextReminderAtUtc, DateTime.UtcNow.AddMinutes(-5))));
        var lost = await world.AnotherVehicleAsync(lotId: null);

        var dashboard = await ApiAssert.OkAsync<DashboardResponse>(await world.Admin.GetAsync("/api/v1/dashboard"));

        Assert.True(dashboard.OnTripNow >= 1);
        Assert.True(dashboard.TripsToday >= 1);
        Assert.Equal(24, dashboard.TripsPerHourToday.Count);
        Assert.Contains(dashboard.NeedsAttention.OverdueTripList, t => t.Id == trip.Id);
        Assert.True(dashboard.NeedsAttention.VehiclesNotAtLot >= 1);
        Assert.True(dashboard.NeedsAttention.VehiclesNotAtLotList.Any(v => v.Id == lost.Id) || dashboard.NeedsAttention.VehiclesNotAtLot > 20);
        await ApiAssert.ErrorAsync(await world.Guard.GetAsync("/api/v1/dashboard"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task Dashboard_lot_fill_lists_active_lots_fullest_first_including_over_capacity()
    {
        var admin = await factory.AdminClientAsync();
        var over = await admin.CreateLotAsync(totalCapacity: 4, baseline: 5);
        var half = await admin.CreateLotAsync(totalCapacity: 10, baseline: 5);
        var closed = await admin.CreateLotAsync(totalCapacity: 10, baseline: 9);
        (await admin.PutAsJsonAsync($"/api/v1/lots/{closed.Id}/status", new { isActive = false, rowVersion = closed.RowVersion })).EnsureSuccessStatusCode();

        var fill = (await ApiAssert.OkAsync<DashboardResponse>(await admin.GetAsync("/api/v1/dashboard"))).LotFill;

        Assert.Equal(new LotFill(over.Id, over.Name, 5, 4), Assert.Single(fill, l => l.LotId == over.Id));
        Assert.Equal(new LotFill(half.Id, half.Name, 5, 10), Assert.Single(fill, l => l.LotId == half.Id));
        Assert.DoesNotContain(fill, l => l.LotId == closed.Id);
        Assert.True(fill.ToList().FindIndex(l => l.LotId == over.Id) < fill.ToList().FindIndex(l => l.LotId == half.Id));
        var withSpaces = fill.Where(l => l.Capacity > 0).Select(l => (double)l.Occupied / l.Capacity).ToList();
        Assert.Equal(withSpaces.OrderByDescending(f => f), withSpaces);
    }

    [Fact]
    public async Task Hours_that_cross_midnight_are_split_by_GST_day_in_reports()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        (await world.EndAsync(trip.Id)).EnsureSuccessStatusCode();

        // 23:00 GST on 14 Nov 2026 to 01:00 GST on 15 Nov 2026 (19:00–21:00 UTC on the 14th).
        var start = new DateTime(2026, 11, 14, 19, 0, 0, DateTimeKind.Utc);
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == trip.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.StartedAtUtc, start).SetProperty(x => x.EndedAtUtc, start.AddHours(2))));

        var both = await ApiAssert.OkAsync<VehicleHoursReport>(await world.Admin.GetAsync($"/api/v1/reports/vehicle-hours?from=2026-11-14&to=2026-11-15&vehicleId={world.Vehicle.Id}"));
        var second = await ApiAssert.OkAsync<VehicleHoursReport>(await world.Admin.GetAsync($"/api/v1/reports/vehicle-hours?from=2026-11-15&to=2026-11-15&vehicleId={world.Vehicle.Id}"));

        var row = Assert.Single(both.Rows);
        Assert.Equal((1, 7200L), (row.Trips, row.TotalSeconds));
        Assert.Equal([new DaySeconds(new DateOnly(2026, 11, 14), 3600), new DaySeconds(new DateOnly(2026, 11, 15), 3600)], row.Days);
        Assert.Equal(3600, Assert.Single(second.Rows).TotalSeconds); // only the part on the 15th
    }

    [Fact]
    public async Task Lot_utilization_trip_log_and_report_ranges()
    {
        var world = await TripWorld.CreateAsync(factory);
        await world.StartedTripAsync();

        var utilization = await ApiAssert.OkAsync<LotUtilizationReport>(await world.Admin.GetAsync($"/api/v1/reports/lot-utilization?lotId={world.Lot.Id}"));
        var log = await ApiAssert.OkAsync<PagedResult<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/reports/trip-log?guardId={world.GuardUser.Id}"));
        var badRange = await world.Admin.GetAsync("/api/v1/reports/vehicle-hours?from=2026-11-15&to=2026-11-01");

        Assert.Equal(1, Assert.Single(utilization.Rows).TripsStarted);
        Assert.Single(log.Items);
        await ApiAssert.ErrorAsync(badRange, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
    }

    [Fact]
    public async Task Audit_log_lists_admin_changes_with_before_and_after()
    {
        var admin = await factory.AdminClientAsync();
        var lot = await admin.CreateLotAsync();
        (await admin.PutAsJsonAsync($"/api/v1/lots/{lot.Id}/status", new { isActive = false, rowVersion = lot.RowVersion })).EnsureSuccessStatusCode();

        var logs = await ApiAssert.OkAsync<PagedResult<AuditLogResponse>>(await admin.GetAsync($"/api/v1/audit-logs?entityType=ParkingLot&entityId={lot.Id}"));

        Assert.Equal(["Deactivate", "Create"], logs.Items.Select(l => l.Action));
        var deactivate = logs.Items[0];
        Assert.Equal("true", deactivate.Before!["isActive"]!.ToJsonString());
        Assert.Equal("false", deactivate.After!["isActive"]!.ToJsonString());
    }
}
