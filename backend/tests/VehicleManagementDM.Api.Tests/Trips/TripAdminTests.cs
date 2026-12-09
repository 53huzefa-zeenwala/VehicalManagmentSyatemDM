using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Trips;

/// <summary>Admin actions on a running trip (D-063).</summary>
[Collection(ApiCollection.Name)]
public sealed class TripAdminTests(ApiFactory factory)
{
    [Fact]
    public async Task An_admin_ends_a_forgotten_trip_now_and_the_guard_who_started_it_is_told_why()
    {
        var world = await TripWorld.CreateAsync(factory);
        var returnLot = await world.Admin.CreateLotAsync();
        var trip = await world.StartedTripAsync();
        var admin = await ApiAssert.OkAsync<MeResponse>(await world.Admin.GetAsync("/api/v1/auth/me"));

        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await AdminEndAsync(world, trip.Id, "Never scanned back in", returnLot.Id));

        Assert.Equal(TripStatus.Ended, ended.Status);
        Assert.Equal((admin.Id, "Never scanned back in"), (ended.EndedBy!.Id, ended.EndNote));
        Assert.Equal(returnLot.Id, ended.ReturnLot!.Id);
        Assert.NotNull(ended.EndedAtUtc);
        Assert.True(ended.EndedByAdmin);
        var vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal((VehicleStatus.Available, returnLot.Id), (vehicle.Status, vehicle.CurrentLot!.Id));

        var notice = Assert.Single(
            (await ApiAssert.OkAsync<NotificationPage>(await world.Guard.GetAsync("/api/v1/notifications"))).Items,
            n => n.Type == NotificationType.TripEndedByAdmin);
        Assert.Equal(trip.Id, notice.TargetId);
        Assert.Contains("Never scanned back in", notice.Body);
        Assert.Contains(returnLot.Name, notice.Body);

        // The guard sees who ended it; lists flag it; the audit log has it; the vehicle can go out again.
        var asGuard = await ApiAssert.OkAsync<TripDetailResponse>(await world.Guard.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal(admin.Id, asGuard.EndedBy!.Id);
        var list = await ApiAssert.OkAsync<PagedResult<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/trips?guardId={world.GuardUser.Id}"));
        Assert.True(Assert.Single(list.Items, t => t.Id == trip.Id).EndedByAdmin);
        var audit = await factory.WithDbAsync((db, _) =>
            db.AuditLogs.AsNoTracking().SingleAsync(a => a.EntityType == "Trip" && a.EntityId == trip.Id));
        Assert.Equal(("TripEnd", admin.Id), (audit.Action, audit.UserId));
        Assert.Contains("Never scanned back in", audit.AfterJson);
        (await world.StartAsync()).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task The_vehicle_can_be_left_not_at_a_lot_and_closed_or_invalid_requests_are_refused()
    {
        var world = await TripWorld.CreateAsync(factory);
        var closedLot = await world.Admin.CreateLotAsync();
        (await world.Admin.PutAsJsonAsync($"/api/v1/lots/{closedLot.Id}/status", new { isActive = false, rowVersion = closedLot.RowVersion })).EnsureSuccessStatusCode();
        var trip = await world.StartedTripAsync();

        await ApiAssert.ErrorAsync(await AdminEndAsync(world, trip.Id, "", null), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(await AdminEndAsync(world, trip.Id, "Closed lot", closedLot.Id), HttpStatusCode.Conflict, ErrorCodes.LotInactive);
        await ApiAssert.ErrorAsync(
            await world.Guard.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/admin-end", new { note = "Not mine to end" }),
            HttpStatusCode.Forbidden,
            ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await AdminEndAsync(world, int.MaxValue, "No such trip", null), HttpStatusCode.NotFound, ErrorCodes.NotFound);

        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await AdminEndAsync(world, trip.Id, "Vehicle at the workshop", null));
        Assert.Null(ended.ReturnLot);
        Assert.Null((await world.AdminVehicleAsync(world.Vehicle.Id)).CurrentLot);

        await ApiAssert.ErrorAsync(await AdminEndAsync(world, trip.Id, "Again", null), HttpStatusCode.Conflict, ErrorCodes.TripNotActive);
    }

    private static Task<HttpResponseMessage> AdminEndAsync(TripWorld world, int tripId, string note, int? vehicleLotId) =>
        world.Admin.PostAsJsonAsync($"/api/v1/trips/{tripId}/admin-end", new { note, vehicleLotId });
}
