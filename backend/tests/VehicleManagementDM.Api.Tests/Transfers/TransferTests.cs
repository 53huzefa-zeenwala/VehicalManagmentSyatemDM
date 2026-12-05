using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Transfers;

/// <summary>Transfers between lots (TRF-01..07, D-026, D-062).</summary>
[Collection(ApiCollection.Name)]
public sealed class TransferTests(ApiFactory factory)
{
    [Fact]
    public async Task Full_transfer_counts_at_the_origin_until_arrival_and_the_chosen_driver_confirms_both_ends()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var (_, bystander) = await world.AnotherStaffAsync();

        var created = await CreateAsync(world, destination.Id);
        Assert.Equal((TransferStatus.PendingDeparture, world.StaffUser.Id), (created.Status, created.Driver!.Id));
        Assert.Empty(created.Warnings);
        Assert.Contains(
            (await ApiAssert.OkAsync<NotificationPage>(await world.Staff.GetAsync("/api/v1/notifications"))).Items,
            n => n.Type == NotificationType.TransferAwaitingDeparture && n.TargetId == created.Id);

        var tasks = await ApiAssert.OkAsync<TransferTasksResponse>(await world.Staff.GetAsync("/api/v1/transfers/tasks"));
        Assert.Contains(tasks.AwaitingDeparture, t => t.Id == created.Id);

        var departed = await ApiAssert.OkAsync<TransferResponse>(await world.Staff.PostAsync($"/api/v1/transfers/{created.Id}/depart", null));
        Assert.Equal((TransferStatus.InTransit, world.StaffUser.Id), (departed.Status, departed.Driver!.Id));
        var vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal((VehicleStatus.Active, world.Lot.Id), (vehicle.Status, vehicle.CurrentLot!.Id)); // still counted at origin (TRF-03)

        // Nobody else can find it or confirm its arrival.
        await ApiAssert.ErrorAsync(await bystander.GetAsync($"/api/v1/transfers/by-vehicle?qr={world.Vehicle.QrToken}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await bystander.PostAsync($"/api/v1/transfers/{created.Id}/arrive", null), HttpStatusCode.NotFound, ErrorCodes.NotFound);

        var byScan = await ApiAssert.OkAsync<TransferResponse>(await world.Staff.GetAsync($"/api/v1/transfers/by-vehicle?qr={world.Vehicle.QrToken}"));
        var arrived = await ApiAssert.OkAsync<TransferResponse>(await world.Staff.PostAsync($"/api/v1/transfers/{byScan.Id}/arrive", null));

        Assert.Equal((TransferStatus.Completed, world.StaffUser.Id), (arrived.Status, arrived.ArrivedBy!.Id));
        Assert.NotNull(arrived.DrivingSeconds);
        vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal((VehicleStatus.Available, destination.Id), (vehicle.Status, vehicle.CurrentLot!.Id));

        var history = await ApiAssert.OkAsync<VehicleManagementDM.Api.Common.Paging.PagedResult<VehicleManagementDM.Api.Features.Vehicles.VehicleHistoryEntry>>(
            await world.Admin.GetAsync($"/api/v1/vehicles/{world.Vehicle.Id}/history"));
        Assert.Contains(history.Items, e => e.Kind == "Transfer" && e.TransferId == created.Id);
        Assert.Contains(history.Items, e => e.Kind == "Create");
    }

    [Fact]
    public async Task Only_the_chosen_driver_sees_the_transfer_and_the_admin_can_change_the_driver_before_departure()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var (other, otherClient) = await world.AnotherStaffAsync();
        var created = await CreateAsync(world, destination.Id);

        var otherTasks = await ApiAssert.OkAsync<TransferTasksResponse>(await otherClient.GetAsync("/api/v1/transfers/tasks"));
        Assert.DoesNotContain(otherTasks.AwaitingDeparture, t => t.Id == created.Id);
        await ApiAssert.ErrorAsync(await otherClient.GetAsync($"/api/v1/transfers/{created.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await otherClient.PostAsync($"/api/v1/transfers/{created.Id}/depart", null), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        Assert.DoesNotContain(await NotificationsAsync(otherClient), n => n.TargetId == created.Id);

        // Same driver again, or someone who isn't an active staff member: refused.
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, created.Id, world.StaffUser.Id), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        var adminMe = await ApiAssert.OkAsync<MeResponse>(await world.Admin.GetAsync("/api/v1/auth/me"));
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, created.Id, adminMe.Id), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(await world.Staff.PutAsJsonAsync($"/api/v1/transfers/{created.Id}/driver", new { driverId = other.Id }), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);

        var changed = await ApiAssert.OkAsync<TransferResponse>(await ChangeDriverAsync(world, created.Id, other.Id));
        Assert.Equal(other.Id, changed.Driver!.Id);
        Assert.Contains(await NotificationsAsync(otherClient), n => n.Type == NotificationType.TransferAwaitingDeparture && n.TargetId == created.Id);
        Assert.Contains(await NotificationsAsync(world.Staff), n => n.Type == NotificationType.TransferReassigned);
        await ApiAssert.ErrorAsync(await world.Staff.GetAsync($"/api/v1/transfers/{created.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        Assert.Equal(created.Id, (await ApiAssert.OkAsync<TransferResponse>(await otherClient.GetAsync($"/api/v1/transfers/{created.Id}"))).Id);

        (await otherClient.PostAsync($"/api/v1/transfers/{created.Id}/depart", null)).EnsureSuccessStatusCode();
        await ApiAssert.ErrorAsync(await ChangeDriverAsync(world, created.Id, world.StaffUser.Id), HttpStatusCode.Conflict, ErrorCodes.TransferInvalidState);
        var busyList = await ApiAssert.OkAsync<VehicleManagementDM.Api.Common.Paging.PagedResult<StaffResponse>>(
            await world.Admin.GetAsync($"/api/v1/staff?search={other.LoginId}"));
        Assert.True(Assert.Single(busyList.Items).IsBusy); // driving the transfer counts (D-026)
        await ApiAssert.ErrorAsync(await world.Staff.PostAsync($"/api/v1/transfers/{created.Id}/arrive", null), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        (await otherClient.PostAsync($"/api/v1/transfers/{created.Id}/arrive", null)).EnsureSuccessStatusCode();

        var list = await ApiAssert.OkAsync<VehicleManagementDM.Api.Common.Paging.PagedResult<TransferResponse>>(
            await world.Admin.GetAsync($"/api/v1/transfers?driverId={other.Id}"));
        Assert.Equal(created.Id, Assert.Single(list.Items).Id);
    }

    [Fact]
    public async Task The_driver_is_told_when_the_admin_cancels_and_a_busy_or_deactivated_driver_is_flagged()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var (inactive, _) = await world.AnotherStaffAsync();
        var inactiveRow = await ApiAssert.OkAsync<StaffResponse>(await world.Admin.GetAsync($"/api/v1/staff/{inactive.Id}"));
        (await world.Admin.PutAsJsonAsync($"/api/v1/staff/{inactive.Id}/status", new { isActive = false, rowVersion = inactiveRow.RowVersion })).EnsureSuccessStatusCode();

        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId = destination.Id, driverId = inactive.Id }),
            HttpStatusCode.BadRequest,
            ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId = destination.Id }),
            HttpStatusCode.BadRequest,
            ErrorCodes.ValidationFailed);

        Assert.False((await ApiAssert.OkAsync<StaffResponse>(await world.Admin.GetAsync($"/api/v1/staff/{world.StaffUser.Id}"))).IsBusy);
        await world.StartedTripAsync(world.Staff, await world.AnotherVehicleAsync());
        Assert.True((await ApiAssert.OkAsync<StaffResponse>(await world.Admin.GetAsync($"/api/v1/staff/{world.StaffUser.Id}"))).IsBusy);
        var busy = await CreateAsync(world, destination.Id);
        Assert.Equal(ErrorCodes.DriverBusy, Assert.Single(busy.Warnings).Code);

        // Given to someone else who is also busy: warned again; a cancel then only tells the current driver.
        var (busyOther, busyOtherClient) = await world.AnotherStaffAsync();
        await world.StartedTripAsync(busyOtherClient, await world.AnotherVehicleAsync());
        var changed = await ApiAssert.OkAsync<TransferResponse>(await ChangeDriverAsync(world, busy.Id, busyOther.Id));
        Assert.Equal(ErrorCodes.DriverBusy, Assert.Single(changed.Warnings).Code);

        (await world.Admin.PostAsync($"/api/v1/transfers/{busy.Id}/cancel", null)).EnsureSuccessStatusCode();
        Assert.Contains(await NotificationsAsync(busyOtherClient), n => n.Type == NotificationType.TransferCancelled && n.TargetId == busy.Id);
        Assert.DoesNotContain(await NotificationsAsync(world.Staff), n => n.Type == NotificationType.TransferCancelled && n.TargetId == busy.Id);
    }

    [Fact]
    public async Task A_vehicle_waiting_for_transfer_cannot_start_a_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        await CreateAsync(world, destination.Id);

        var lookup = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.Staff.GetAsync($"/api/v1/vehicles/lookup?qr={world.Vehicle.QrToken}"));
        var start = await world.StartAsync();
        var second = await world.Admin.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId = destination.Id, driverId = world.StaffUser.Id });

        Assert.Equal(ErrorCodes.VehicleInTransfer, lookup.BlockReason!.Code);
        await ApiAssert.ErrorAsync(start, HttpStatusCode.Conflict, ErrorCodes.VehicleInTransfer);
        await ApiAssert.ErrorAsync(second, HttpStatusCode.Conflict, ErrorCodes.VehicleInTransfer);
    }

    [Fact]
    public async Task Driving_a_transfer_counts_as_the_one_active_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var transfer = await CreateAsync(world, destination.Id);
        var other = await world.AnotherVehicleAsync();
        (await world.Staff.PostAsync($"/api/v1/transfers/{transfer.Id}/depart", null)).EnsureSuccessStatusCode();

        var (onTripUser, onTrip) = await world.AnotherStaffAsync();
        await world.StartedTripAsync(onTrip, other);
        var secondTransfer = await ApiAssert.OkAsync<TransferResponse>(await world.Admin.PostAsJsonAsync(
            "/api/v1/transfers", new { vehicleId = (await world.AnotherVehicleAsync()).Id, toLotId = destination.Id, driverId = onTripUser.Id }));

        await ApiAssert.ErrorAsync(await world.StartAsync(vehicle: await world.AnotherVehicleAsync()), HttpStatusCode.Conflict, ErrorCodes.StaffHasActiveTrip);
        await ApiAssert.ErrorAsync(await onTrip.PostAsync($"/api/v1/transfers/{secondTransfer.Id}/depart", null), HttpStatusCode.Conflict, ErrorCodes.StaffHasActiveTrip);
        Assert.True((await ApiAssert.OkAsync<StaffResponse>(await world.Admin.GetAsync($"/api/v1/staff/{world.StaffUser.Id}"))).IsBusy);
    }

    [Fact]
    public async Task Cancel_only_before_departure_and_invalid_targets_are_refused()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var closed = await world.Admin.CreateLotAsync();
        (await world.Admin.PutAsJsonAsync($"/api/v1/lots/{closed.Id}/status", new { isActive = false, rowVersion = closed.RowVersion })).EnsureSuccessStatusCode();

        var sameLot = await world.Admin.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId = world.Lot.Id, driverId = world.StaffUser.Id });
        var inactive = await world.Admin.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId = closed.Id, driverId = world.StaffUser.Id });
        var first = await CreateAsync(world, destination.Id);
        var cancelled = await ApiAssert.OkAsync<TransferResponse>(await world.Admin.PostAsync($"/api/v1/transfers/{first.Id}/cancel", null));
        var second = await CreateAsync(world, destination.Id);
        (await world.Staff.PostAsync($"/api/v1/transfers/{second.Id}/depart", null)).EnsureSuccessStatusCode();
        var tooLate = await world.Admin.PostAsync($"/api/v1/transfers/{second.Id}/cancel", null);
        var departAgain = await world.Staff.PostAsync($"/api/v1/transfers/{second.Id}/depart", null);

        await ApiAssert.ErrorAsync(sameLot, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(inactive, HttpStatusCode.Conflict, ErrorCodes.LotInactive);
        Assert.Equal(TransferStatus.Cancelled, cancelled.Status);
        await ApiAssert.ErrorAsync(tooLate, HttpStatusCode.Conflict, ErrorCodes.TransferInvalidState);
        await ApiAssert.ErrorAsync(departAgain, HttpStatusCode.Conflict, ErrorCodes.TransferInvalidState);
        await ApiAssert.ErrorAsync(await world.Staff.PostAsJsonAsync("/api/v1/transfers", new { vehicleId = 1, toLotId = 1 }), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task Transfer_driving_time_counts_in_staff_hours()
    {
        var world = await TripWorld.CreateAsync(factory);
        var destination = await world.Admin.CreateLotAsync();
        var transfer = await CreateAsync(world, destination.Id);
        (await world.Staff.PostAsync($"/api/v1/transfers/{transfer.Id}/depart", null)).EnsureSuccessStatusCode();
        (await world.Staff.PostAsync($"/api/v1/transfers/{transfer.Id}/arrive", null)).EnsureSuccessStatusCode();
        var departed = new DateTime(2026, 11, 12, 6, 0, 0, DateTimeKind.Utc);
        await factory.WithDbAsync(db => db.Transfers.Where(t => t.Id == transfer.Id).ExecuteUpdateAsync(s => s
            .SetProperty(t => t.DepartedAtUtc, departed)
            .SetProperty(t => t.ArrivedAtUtc, departed.AddMinutes(45))));

        var hours = await ApiAssert.OkAsync<StaffTripsResponse>(await world.Admin.GetAsync($"/api/v1/staff/{world.StaffUser.Id}/trips?from=2026-11-12&to=2026-11-12"));

        Assert.Equal(45 * 60, hours.TotalSeconds);
    }

    private static async Task<IReadOnlyList<NotificationResponse>> NotificationsAsync(HttpClient client) =>
        (await ApiAssert.OkAsync<NotificationPage>(await client.GetAsync("/api/v1/notifications"))).Items;

    private static Task<HttpResponseMessage> ChangeDriverAsync(TripWorld world, int transferId, int driverId) =>
        world.Admin.PutAsJsonAsync($"/api/v1/transfers/{transferId}/driver", new { driverId });

    private static async Task<TransferResponse> CreateAsync(TripWorld world, int toLotId)
    {
        var response = await world.Admin.PostAsJsonAsync(
            "/api/v1/transfers", new { vehicleId = world.Vehicle.Id, toLotId, driverId = world.StaffUser.Id, note = "Rebalance" });
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        return await ApiAssert.OkAsync<TransferResponse>(response);
    }
}
