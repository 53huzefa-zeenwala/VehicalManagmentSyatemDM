using System.Net;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Reports;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Operations;

/// <summary>Live parking and per-type over-capacity on the dashboard (D-065).</summary>
[Collection(ApiCollection.Name)]
public sealed class ParkingTests(ApiFactory factory)
{
    [Fact]
    public async Task Parking_shows_each_lot_with_its_vehicles_and_who_sent_each_trip_out()
    {
        var world = await TripWorld.CreateAsync(factory);
        var tight = await world.Admin.CreateLotAsync(
            totalCapacity: 5,
            typeCapacities: [new { vehicleTypeId = world.Type.Id, capacity = 1, baselineOccupied = 0 }]);
        var parkedA = await world.AnotherVehicleAsync(tight.Id);
        var parkedB = await world.AnotherVehicleAsync(tight.Id); // 2 of a type with room for 1
        var staying = await world.AnotherVehicleAsync();
        var loose = await world.AnotherVehicleAsync(lotId: null);
        var trip = await world.StartedTripAsync();

        var parking = await ApiAssert.OkAsync<ParkingResponse>(await world.Admin.GetAsync("/api/v1/parking"));

        var home = Assert.Single(parking.Lots, l => l.Lot.Id == world.Lot.Id);
        Assert.Equal(staying.Id, Assert.Single(home.Vehicles).Id); // the trip's vehicle left
        Assert.Equal(1, home.Total.Occupied);

        var full = Assert.Single(parking.Lots, l => l.Lot.Id == tight.Id);
        Assert.Equal([parkedA.Id, parkedB.Id], full.Vehicles.Select(v => v.Id).Order());
        Assert.All(full.Vehicles, v => Assert.Null(v.Trip));
        Assert.Equal((1, 2, -1), (full.ByType[0].Capacity, full.ByType[0].Occupied, full.ByType[0].Available));

        var out_ = Assert.Single(parking.OnTrip, v => v.Id == world.Vehicle.Id);
        Assert.Equal((trip.Id, world.GuardUser.FullName, world.Lot.Name, false), (out_.Trip!.Id, out_.Trip.StartedBy, out_.Trip.OriginLot, out_.Trip.IsOverdue));
        Assert.Equal(VehicleStatus.Active, out_.Status);
        Assert.Null(Assert.Single(parking.NotAtLot, v => v.Id == loose.Id).Trip);

        await ApiAssert.ErrorAsync(await world.Guard.GetAsync("/api/v1/parking"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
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
