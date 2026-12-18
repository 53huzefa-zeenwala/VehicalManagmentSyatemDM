using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Time;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Trips;

/// <summary>Scanning a vehicle and sending it Out (QR-05/06, BR-02..04, D-072).</summary>
[Collection(ApiCollection.Name)]
public sealed class TripStartTests(ApiFactory factory)
{
    [Fact]
    public async Task Lookup_by_QR_or_typed_registration_shows_the_vehicle_going_Out()
    {
        var world = await TripWorld.CreateAsync(factory);
        var typed = world.Vehicle.RegistrationNumber.Replace(" ", "-").ToLowerInvariant();

        var byQr = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync());
        var byRegistration = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.Guard.GetAsync($"/api/v1/vehicles/lookup?registration={typed}"));

        Assert.Equal(ScanDirection.Out, byQr.Direction);
        Assert.Null(byQr.BlockReason);
        Assert.False(byQr.MovesToYourLot);
        Assert.Null(byQr.OpenTrip);
        Assert.Equal(world.Lot.Id, byQr.YourLot.Id);
        Assert.Equal(world.Vehicle.Id, byRegistration.Vehicle.Id);
        Assert.Equal(world.Lot.Id, byQr.Vehicle.CurrentLot?.Id);
    }

    [Fact]
    public async Task Lookup_blocks_maintenance_and_inactive_vehicles_and_flags_a_move_from_elsewhere()
    {
        var world = await TripWorld.CreateAsync(factory);
        var notAtLot = await world.AnotherVehicleAsync(lotId: null);
        var maintenance = await world.AnotherVehicleAsync();
        (await world.Admin.PutAsJsonAsync($"/api/v1/vehicles/{maintenance.Id}/status", new { status = "UnderMaintenance", rowVersion = maintenance.RowVersion })).EnsureSuccessStatusCode();

        var missing = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync(vehicle: notAtLot));
        var inMaintenance = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync(vehicle: maintenance));

        Assert.Equal((ScanDirection.Out, true, null), (missing.Direction, missing.MovesToYourLot, missing.BlockReason));
        Assert.Equal(ErrorCodes.VehicleNotAvailable, inMaintenance.BlockReason!.Code);
        Assert.Contains("maintenance", inMaintenance.BlockReason.Message);
        await ApiAssert.ErrorAsync(await world.StartAsync(vehicle: maintenance), HttpStatusCode.Conflict, ErrorCodes.VehicleNotAvailable);
    }

    [Fact]
    public async Task Unknown_QR_is_VEHICLE_NOT_FOUND_and_admins_cannot_scan()
    {
        var world = await TripWorld.CreateAsync(factory);

        await ApiAssert.ErrorAsync(await world.Guard.GetAsync("/api/v1/vehicles/lookup?qr=AAAAAAAAAAAAAAAAAAAAAA"), HttpStatusCode.NotFound, ErrorCodes.VehicleNotFound);
        await ApiAssert.ErrorAsync(await world.LookupAsync(world.Admin), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task A_guard_without_a_lot_can_sign_in_but_not_scan()
    {
        var world = await TripWorld.CreateAsync(factory);
        var noLot = await factory.GuardClientAsync();

        await ApiAssert.ErrorAsync(await world.LookupAsync(noLot), HttpStatusCode.Conflict, ErrorCodes.GuardHasNoLot);
        await ApiAssert.ErrorAsync(await world.StartAsync(noLot), HttpStatusCode.Conflict, ErrorCodes.GuardHasNoLot);
        Assert.Equal(HttpStatusCode.OK, (await noLot.GetAsync("/api/v1/auth/me")).StatusCode);
    }

    [Fact]
    public async Task Start_takes_the_vehicle_out_of_the_guards_lot()
    {
        var world = await TripWorld.CreateAsync(factory, lotCapacity: 5);
        var before = await ApiAssert.OkAsync<LotResponse>(await world.Guard.GetAsync($"/api/v1/lots/{world.Lot.Id}"));

        var response = await world.StartAsync();
        var trip = await ApiAssert.OkAsync<TripDetailResponse>(response);

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        Assert.Equal(TripStatus.Active, trip.Status);
        Assert.Equal(world.Lot.Id, trip.OriginLot.Id);
        Assert.Equal(world.GuardUser.Id, trip.StartedBy.Id);
        Assert.Equal(world.Vehicle.Id, trip.Vehicle.Id);
        Assert.False(trip.MovedToOrigin);
        Assert.False(trip.IsOverdue);
        Assert.Equal(Gst.EndOfDayUtc(trip.StartedAtUtc), trip.NextReminderAtUtc); // overdue only the next day (D-069)

        var vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal(VehicleStatus.Active, vehicle.Status);
        Assert.Null(vehicle.CurrentLot);
        Assert.False(vehicle.IsNotAtLot);

        var after = await ApiAssert.OkAsync<LotResponse>(await world.Guard.GetAsync($"/api/v1/lots/{world.Lot.Id}"));
        Assert.Equal(before.Total.Occupied - 1, after.Total.Occupied);
    }

    [Fact]
    public async Task A_vehicle_at_another_lot_or_none_is_moved_to_the_guards_lot_first_and_the_move_is_recorded()
    {
        var world = await TripWorld.CreateAsync(factory);
        var otherLot = await world.Admin.CreateLotAsync();
        var elsewhere = await world.AnotherVehicleAsync(otherLot.Id);
        var nowhere = await world.AnotherVehicleAsync(lotId: null);

        var fromOther = await world.StartedTripAsync(vehicle: elsewhere);
        var fromNowhere = await world.StartedTripAsync(vehicle: nowhere);

        Assert.Equal((world.Lot.Id, true, otherLot.Id), (fromOther.OriginLot.Id, fromOther.MovedToOrigin, fromOther.MovedFromLot?.Id));
        Assert.Equal((world.Lot.Id, true, null), (fromNowhere.OriginLot.Id, fromNowhere.MovedToOrigin, fromNowhere.MovedFromLot));
    }

    [Fact]
    public async Task Signature_is_visible_to_admins_and_the_guards_who_started_or_ended_the_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var (_, colleague) = await world.AnotherGuardAsync();

        Assert.NotNull(trip.SignatureUrl);
        Assert.Equal(HttpStatusCode.OK, (await world.Guard.GetAsync(trip.SignatureUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await world.Admin.GetAsync(trip.SignatureUrl)).StatusCode);
        await ApiAssert.ErrorAsync(await colleague.GetAsync(trip.SignatureUrl), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);

        // A colleague who scans it In can open the trip, signature included.
        (await world.EndAsync(trip.Id, colleague)).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.OK, (await colleague.GetAsync(trip.SignatureUrl)).StatusCode);
    }

    [Fact]
    public async Task A_trip_starts_without_a_signature()
    {
        var world = await TripWorld.CreateAsync(factory);
        var unsigned = await world.AnotherVehicleAsync();

        var withoutField = await world.Guard.PostAsJsonAsync("/api/v1/trips", new { vehicleQrToken = world.Vehicle.QrToken });
        var empty = await world.Guard.PostAsJsonAsync("/api/v1/trips", new { vehicleQrToken = unsigned.QrToken, signaturePngBase64 = "" });

        foreach (var response in new[] { withoutField, empty })
        {
            Assert.Equal(HttpStatusCode.Created, response.StatusCode);
            var trip = await ApiAssert.OkAsync<TripDetailResponse>(response);
            Assert.Equal(TripStatus.Active, trip.Status);
            Assert.Null(trip.SignatureUrl);
            var stored = await factory.WithDbAsync((db, _) => db.Trips.Where(t => t.Id == trip.Id).Select(t => t.SignatureFileName).SingleAsync());
            Assert.Null(stored);
        }
    }

    [Fact]
    public async Task A_guard_can_send_many_vehicles_out_but_each_vehicle_only_once()
    {
        var world = await TripWorld.CreateAsync(factory);
        await world.StartedTripAsync();
        var second = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        var (_, colleague) = await world.AnotherGuardAsync();

        Assert.Equal(TripStatus.Active, second.Status);
        await ApiAssert.ErrorAsync(await world.StartAsync(colleague), HttpStatusCode.Conflict, ErrorCodes.VehicleNotAvailable);
    }

    [Fact]
    public async Task Two_phones_starting_the_same_vehicle_at_once_give_exactly_one_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (_, colleague) = await world.AnotherGuardAsync();

        var responses = await Task.WhenAll(world.StartAsync(), world.StartAsync(colleague));

        Assert.Single(responses, r => r.StatusCode == HttpStatusCode.Created);
        var loser = Assert.Single(responses, r => r.StatusCode != HttpStatusCode.Created);
        await ApiAssert.ErrorAsync(loser, HttpStatusCode.Conflict, ErrorCodes.VehicleNotAvailable);
    }

    [Fact]
    public async Task A_guard_whose_lot_is_inactive_cannot_scan_Out()
    {
        var world = await TripWorld.CreateAsync(factory);
        var lot = await ApiAssert.OkAsync<LotResponse>(await world.Admin.GetAsync($"/api/v1/lots/{world.Lot.Id}"));
        (await world.Admin.PutAsJsonAsync($"/api/v1/lots/{lot.Id}/status", new { isActive = false, rowVersion = lot.RowVersion })).EnsureSuccessStatusCode();

        var lookup = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync());

        Assert.Equal(ErrorCodes.LotInactive, lookup.BlockReason!.Code);
        await ApiAssert.ErrorAsync(await world.StartAsync(), HttpStatusCode.Conflict, ErrorCodes.LotInactive);
    }

    [Fact]
    public async Task Bad_signature_and_missing_vehicle_are_rejected()
    {
        var world = await TripWorld.CreateAsync(factory);

        await ApiAssert.ErrorAsync(await world.StartAsync(signature: "not base64!!"), HttpStatusCode.BadRequest, ErrorCodes.InvalidFile);
        await ApiAssert.ErrorAsync(await world.StartAsync(signature: Convert.ToBase64String("GIF89a fake"u8.ToArray())), HttpStatusCode.BadRequest, ErrorCodes.InvalidFile);

        var noVehicle = await world.Guard.PostAsJsonAsync("/api/v1/trips", new { signaturePngBase64 = TripWorld.Signature });
        var body = await ApiAssert.ErrorAsync(noVehicle, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        Assert.Contains("vehicleQrToken", body.Errors!.Keys);

        // Nothing was started by the failed attempts.
        var mine = await ApiAssert.OkAsync<GuardTripsResponse>(await world.Guard.GetAsync("/api/v1/trips/mine"));
        Assert.Empty(mine.Open);
    }
}
