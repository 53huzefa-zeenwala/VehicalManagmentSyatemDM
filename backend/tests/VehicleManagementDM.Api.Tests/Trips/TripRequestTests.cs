using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Reports;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Trips;

/// <summary>Drivers' emergency requests and the admins' answers (D-064).</summary>
[Collection(ApiCollection.Name)]
public sealed class TripRequestTests(ApiFactory factory)
{
    [Fact]
    public async Task A_cancel_request_reaches_the_admins_and_an_admin_cancels_the_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var admin = await ApiAssert.OkAsync<MeResponse>(await world.Admin.GetAsync("/api/v1/auth/me"));

        var sent = await SendAsync(world.Staff, trip.Id, "CancelRide", "Customer cancelled the job");
        Assert.Equal(HttpStatusCode.Created, sent.StatusCode);
        var asDriver = await ApiAssert.OkAsync<TripDetailResponse>(sent);
        var open = Assert.Single(asDriver.Requests);
        Assert.Equal((TripRequestKind.CancelRide, TripRequestStatus.Open, world.StaffUser.Id), (open.Kind, open.Status, open.RequestedBy.Id));
        await ApiAssert.ErrorAsync(await SendAsync(world.Staff, trip.Id, "ChangeDriver", "Another one"), HttpStatusCode.Conflict, ErrorCodes.RequestAlreadyOpen);
        var (free, _) = await world.AnotherStaffAsync();
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, open.Id, free.Id), HttpStatusCode.Conflict, ErrorCodes.RequestKindMismatch);

        // Every admin is told; the admin lists, Live and the dashboard show it.
        var notice = Assert.Single(await NotificationsAsync(world.Admin, trip.Id), n => n.Type == NotificationType.TripRequestOpened);
        Assert.Contains("Customer cancelled the job", notice.Body);
        Assert.Equal("Trip", notice.TargetType);
        var waiting = await ApiAssert.OkAsync<PagedResult<TripRequestResponse>>(await world.Admin.GetAsync("/api/v1/trip-requests?status=Open&pageSize=100"));
        Assert.Equal(world.Vehicle.Id, Assert.Single(waiting.Items, r => r.Id == open.Id).Vehicle.Id);
        var live = await ApiAssert.OkAsync<List<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/trips/live?lotId={world.Lot.Id}"));
        Assert.True(Assert.Single(live, t => t.Id == trip.Id).HasOpenRequest);
        var dashboard = await ApiAssert.OkAsync<DashboardResponse>(await world.Admin.GetAsync("/api/v1/dashboard"));
        Assert.Contains(dashboard.NeedsAttention.OpenRequestList, r => r.Id == open.Id);

        var cancelled = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.PostAsJsonAsync(
            $"/api/v1/trip-requests/{open.Id}/cancel-trip",
            new { category = "Other", note = "Job cancelled by the customer", vehicleLotId = world.Lot.Id }));

        Assert.Equal(TripStatus.Cancelled, cancelled.Status);
        Assert.Equal(new CancelInfo(CancelCategory.Other, "Job cancelled by the customer"), cancelled.Cancel);
        Assert.Equal(admin.Id, cancelled.EndedBy!.Id);
        var done = Assert.Single(cancelled.Requests);
        Assert.Equal((TripRequestStatus.Done, admin.Id, "Job cancelled by the customer"), (done.Status, done.HandledBy!.Id, done.OutcomeNote));
        var vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal((VehicleStatus.Available, world.Lot.Id), (vehicle.Status, vehicle.CurrentLot!.Id));
        Assert.Equal(HttpStatusCode.NoContent, (await world.Staff.GetAsync("/api/v1/trips/active")).StatusCode);

        var told = Assert.Single(await NotificationsAsync(world.Staff, trip.Id), n => n.Type == NotificationType.TripRequestDone);
        Assert.Contains("Job cancelled by the customer", told.Body);
        var actions = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => (a.EntityType == "Trip" && a.EntityId == trip.Id) || (a.EntityType == "TripRequest" && a.EntityId == open.Id))
            .Select(a => a.Action)
            .ToListAsync());
        Assert.Equal(["RequestDone", "TripCancel"], actions.Order());

        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync($"/api/v1/trip-requests/{open.Id}/dismiss", new { note = "Too late" }),
            HttpStatusCode.Conflict,
            ErrorCodes.RequestNotOpen);
    }

    [Fact]
    public async Task A_change_driver_request_moves_the_trip_to_a_free_driver()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var (busyUser, busy) = await world.AnotherStaffAsync();
        await world.StartedTripAsync(busy, await world.AnotherVehicleAsync());
        var (nextUser, next) = await world.AnotherStaffAsync();
        var open = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await SendAsync(world.Staff, trip.Id, "ChangeDriver", "Feeling unwell"))).Requests);

        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, open.Id, busyUser.Id), HttpStatusCode.Conflict, ErrorCodes.DriverBusy);
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, open.Id, world.StaffUser.Id), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, open.Id, int.MaxValue), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        var admin = await ApiAssert.OkAsync<MeResponse>(await world.Admin.GetAsync("/api/v1/auth/me"));
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, open.Id, admin.Id), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync($"/api/v1/trip-requests/{open.Id}/cancel-trip", new { category = "Other", note = "Wrong action", vehicleLotId = (int?)null }),
            HttpStatusCode.Conflict,
            ErrorCodes.RequestKindMismatch);

        var moved = await ApiAssert.OkAsync<TripDetailResponse>(await ChangeDriverAsync(world, open.Id, nextUser.Id, "Nasser takes over"));

        Assert.Equal((TripStatus.Active, nextUser.Id), (moved.Status, moved.CurrentStaff.Id));
        var handOver = moved.Segments[^1];
        Assert.Equal((SegmentKind.HandOver, nextUser.Id, "Feeling unwell"), (handOver.Kind, handOver.Staff.Id, handOver.Reason));
        Assert.NotNull(moved.Segments[0].EndedAtUtc);
        Assert.Equal(TripRequestStatus.Done, Assert.Single(moved.Requests).Status);
        Assert.Equal(trip.Id, (await ApiAssert.OkAsync<TripDetailResponse>(await next.GetAsync("/api/v1/trips/active"))).Id);
        Assert.Equal(HttpStatusCode.NoContent, (await world.Staff.GetAsync("/api/v1/trips/active")).StatusCode);
        await ApiAssert.ErrorAsync(
            await world.Staff.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/end", new { vehicleQrToken = world.Vehicle.QrToken, returnLotId = world.Lot.Id }),
            HttpStatusCode.Forbidden,
            ErrorCodes.NotYourTrip);

        Assert.Single(await NotificationsAsync(world.Staff, trip.Id), n => n.Type == NotificationType.TripRequestDone && n.Body.Contains(nextUser.FullName));
        Assert.Single(await NotificationsAsync(next, trip.Id), n => n.Type == NotificationType.TripAssigned && n.Body.Contains("Nasser takes over"));
        var audit = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking().SingleAsync(a => a.EntityType == "Trip" && a.EntityId == trip.Id));
        Assert.Equal("DriverChange", audit.Action);

        // The new driver doesn't see the previous driver's request or reason, and can send their own; the old one can't.
        var asNewDriver = await ApiAssert.OkAsync<TripDetailResponse>(await next.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Empty(asNewDriver.Requests);
        Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await world.Staff.GetAsync($"/api/v1/trips/{trip.Id}"))).Requests);
        await ApiAssert.ErrorAsync(await SendAsync(world.Staff, trip.Id, "CancelRide", "Still unwell"), HttpStatusCode.Forbidden, ErrorCodes.NotYourTrip);
        var own = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await SendAsync(next, trip.Id, "CancelRide", "Customer left"))).Requests);
        Assert.Equal((nextUser.Id, TripRequestStatus.Open), (own.RequestedBy.Id, own.Status));
        Assert.Equal(2, (await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"))).Requests.Count);

        // The new driver ends it as usual.
        (await next.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/end", new { vehicleQrToken = world.Vehicle.QrToken, returnLotId = world.Lot.Id })).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task A_dismissed_request_leaves_the_trip_running_and_an_ended_trip_closes_its_request()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var (_, stranger) = await world.AnotherStaffAsync();

        await ApiAssert.ErrorAsync(await SendAsync(world.Staff, trip.Id, "CancelRide", "  a  "), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(await SendAsync(world.Staff, trip.Id, null, "No kind given"), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(await SendAsync(stranger, trip.Id, "CancelRide", "Not my trip"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        var first = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await SendAsync(world.Staff, trip.Id, "CancelRide", "Traffic jam"))).Requests);

        await ApiAssert.ErrorAsync(await world.Staff.GetAsync("/api/v1/trip-requests"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(
            await world.Staff.PostAsJsonAsync($"/api/v1/trip-requests/{first.Id}/dismiss", new { note = "Self-service" }),
            HttpStatusCode.Forbidden,
            ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync("/api/v1/trip-requests/2147483647/dismiss", new { note = "Nothing here" }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync($"/api/v1/trip-requests/{first.Id}/dismiss", new { note = "  b " }),
            HttpStatusCode.BadRequest,
            ErrorCodes.ValidationFailed);

        var dismissed = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.PostAsJsonAsync(
            $"/api/v1/trip-requests/{first.Id}/dismiss", new { note = "Wait it out, the road clears soon" }));

        Assert.Equal(TripStatus.Active, dismissed.Status);
        Assert.Equal((TripRequestStatus.Dismissed, "Wait it out, the road clears soon"), (dismissed.Requests[0].Status, dismissed.Requests[0].OutcomeNote));
        var told = Assert.Single(await NotificationsAsync(world.Staff, trip.Id), n => n.Type == NotificationType.TripRequestDismissed);
        Assert.Contains("Wait it out, the road clears soon.", told.Body);

        // A new request is allowed; ending the trip closes it.
        var second = Assert.Single(
            (await ApiAssert.OkAsync<TripDetailResponse>(await SendAsync(world.Staff, trip.Id, "ChangeDriver", "Still stuck"))).Requests,
            r => r.Status == TripRequestStatus.Open);
        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await world.Staff.PostAsJsonAsync(
            $"/api/v1/trips/{trip.Id}/end", new { vehicleQrToken = world.Vehicle.QrToken, returnLotId = world.Lot.Id }));
        var closed = Assert.Single(ended.Requests, r => r.Id == second.Id);
        Assert.Equal((TripRequestStatus.Closed, null), (closed.Status, closed.HandledBy));
        Assert.NotNull(closed.HandledAtUtc);
        var (free, _) = await world.AnotherStaffAsync();
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, second.Id, free.Id), HttpStatusCode.Conflict, ErrorCodes.RequestNotOpen);
    }

    [Fact]
    public async Task An_admin_ending_the_trip_closes_its_open_request()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var admin = await ApiAssert.OkAsync<MeResponse>(await world.Admin.GetAsync("/api/v1/auth/me"));
        var open = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await SendAsync(world.Staff, trip.Id, "CancelRide", "Breakdown"))).Requests);

        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.PostAsJsonAsync(
            $"/api/v1/trips/{trip.Id}/admin-end", new { note = "Towed back?", vehicleLotId = (int?)null }));

        var closed = Assert.Single(ended.Requests);
        Assert.Equal((open.Id, TripRequestStatus.Closed, admin.Id), (closed.Id, closed.Status, closed.HandledBy!.Id));
        var notice = Assert.Single(await NotificationsAsync(world.Staff, trip.Id), n => n.Type == NotificationType.TripEndedByAdmin);
        Assert.Contains("Reason: Towed back? The vehicle", notice.Body);
    }

    private static Task<HttpResponseMessage> SendAsync(HttpClient staff, int tripId, string? kind, string reason) =>
        staff.PostAsJsonAsync($"/api/v1/trips/{tripId}/requests", new { kind, reason });

    private static Task<HttpResponseMessage> ChangeDriverAsync(TripWorld world, int requestId, int newDriverId, string? note = null) =>
        world.Admin.PostAsJsonAsync($"/api/v1/trip-requests/{requestId}/change-driver", new { newDriverId, note });

    private static async Task<List<NotificationResponse>> NotificationsAsync(HttpClient client, int tripId) =>
        (await ApiAssert.OkAsync<NotificationPage>(await client.GetAsync("/api/v1/notifications?pageSize=100")))
            .Items.Where(n => n.TargetType == "Trip" && n.TargetId == tripId).ToList();
}
