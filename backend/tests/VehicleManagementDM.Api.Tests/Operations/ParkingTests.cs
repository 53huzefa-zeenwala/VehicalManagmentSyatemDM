using System.Net;
using System.Net.Http.Json;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Reports;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Operations;

/// <summary>Live parking and per-type over-capacity on the dashboard (D-065).</summary>
[Collection(ApiCollection.Name)]
public sealed class ParkingTests(ApiFactory factory)
{
    [Fact]
    public async Task Parking_shows_each_lot_with_its_vehicles_and_what_each_vehicle_is_doing()
    {
        var world = await TripWorld.CreateAsync(factory);
        var tight = await world.Admin.CreateLotAsync(
            totalCapacity: 5,
            typeCapacities: [new { vehicleTypeId = world.Type.Id, capacity = 1, baselineOccupied = 0 }]);
        var parkedA = await world.AnotherVehicleAsync(tight.Id);
        var parkedB = await world.AnotherVehicleAsync(tight.Id); // 2 of a type with room for 1
        var moving = await world.AnotherVehicleAsync();
        var loose = await world.AnotherVehicleAsync(lotId: null);
        var trip = await world.StartedTripAsync();
        var (driverUser, driverClient) = await world.AnotherStaffAsync();
        var transfer = await world.Admin.PostAsJsonAsync(
            "/api/v1/transfers", new { vehicleId = moving.Id, toLotId = tight.Id, driverId = driverUser.Id, note = (string?)null });
        Assert.Equal(HttpStatusCode.Created, transfer.StatusCode);

        var parking = await ApiAssert.OkAsync<ParkingResponse>(await world.Admin.GetAsync("/api/v1/parking"));

        var home = Assert.Single(parking.Lots, l => l.Lot.Id == world.Lot.Id);
        var waiting = Assert.Single(home.Vehicles); // the trip's vehicle left; the transfer's still counts here
        Assert.Equal((moving.Id, ParkingActivityKind.TransferWaiting, driverUser.FullName, tight.Name), (waiting.Id, waiting.Activity!.Kind, waiting.Activity.Driver, waiting.Activity.Place));
        Assert.Equal(1, home.Total.Occupied);

        var full = Assert.Single(parking.Lots, l => l.Lot.Id == tight.Id);
        Assert.Equal([parkedA.Id, parkedB.Id], full.Vehicles.Select(v => v.Id).Order());
        Assert.All(full.Vehicles, v => Assert.Null(v.Activity));
        Assert.Equal((1, 2, -1), (full.ByType[0].Capacity, full.ByType[0].Occupied, full.ByType[0].Available));

        var out_ = Assert.Single(parking.OnTrip, v => v.Id == world.Vehicle.Id);
        Assert.Equal((ParkingActivityKind.Trip, trip.Id, world.StaffUser.FullName, false), (out_.Activity!.Kind, out_.Activity.Id, out_.Activity.Driver, out_.Activity.IsOverdue));
        Assert.Equal($"{trip.Destination.Area} · {trip.Destination.Location}", out_.Activity.Place);
        Assert.Equal(VehicleStatus.Active, out_.Status);
        Assert.Null(Assert.Single(parking.NotAtLot, v => v.Id == loose.Id).Activity);

        await ApiAssert.ErrorAsync(await world.Staff.GetAsync("/api/v1/parking"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);

        // Once the driver leaves, the vehicle is on its way but still counts at its lot until it arrives (TRF-03).
        var created = await ApiAssert.OkAsync<TransferResponse>(transfer);
        var departed = await ApiAssert.OkAsync<TransferResponse>(await driverClient.PostAsync($"/api/v1/transfers/{created.Id}/depart", null));
        parking = await ApiAssert.OkAsync<ParkingResponse>(await world.Admin.GetAsync("/api/v1/parking"));
        var onTheWay = Assert.Single(Assert.Single(parking.Lots, l => l.Lot.Id == world.Lot.Id).Vehicles).Activity!;
        Assert.Equal((ParkingActivityKind.TransferOnTheWay, created.Id, departed.DepartedAtUtc), (onTheWay.Kind, onTheWay.Id, (DateTime?)onTheWay.SinceUtc));
    }

    [Fact]
    public async Task The_dashboard_flags_a_vehicle_type_over_its_own_capacity()
    {
        var world = await TripWorld.CreateAsync(factory);
        var tight = await world.Admin.CreateLotAsync(
            totalCapacity: 1,
            typeCapacities: [new { vehicleTypeId = world.Type.Id, capacity = 1, baselineOccupied = 0 }]);
        await world.AnotherVehicleAsync(tight.Id);
        await world.AnotherVehicleAsync(tight.Id);

        var dashboard = await ApiAssert.OkAsync<DashboardResponse>(await world.Admin.GetAsync("/api/v1/dashboard"));

        var rows = dashboard.NeedsAttention.LotsOverCapacity.Where(l => l.Lot.Id == tight.Id).ToList();
        Assert.Equal(2, rows.Count);
        var whole = Assert.Single(rows, r => r.Type is null);
        Assert.Equal((1, 2, null), (whole.Capacity, whole.Occupied, whole.Category));
        var type = Assert.Single(rows, r => r.Type == world.Type.Name);
        Assert.Equal((1, 2), (type.Capacity, type.Occupied));
        Assert.NotNull(type.Category);
        Assert.DoesNotContain(dashboard.NeedsAttention.LotsOverCapacity, l => l.Lot.Id == world.Lot.Id);
    }
}
