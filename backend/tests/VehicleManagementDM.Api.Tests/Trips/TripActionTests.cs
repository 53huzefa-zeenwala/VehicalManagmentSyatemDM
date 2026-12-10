using System.Net;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Trips;

/// <summary>Scanning a vehicle In, the guard's trips, history and the live view (TRP-05..12, BR-09, D-072).</summary>
[Collection(ApiCollection.Name)]
public sealed class TripActionTests(ApiFactory factory)
{
    [Fact]
    public async Task Scanning_a_vehicle_on_a_trip_shows_In_with_its_open_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var otherLot = await world.Admin.CreateLotAsync();
        var (_, atOtherLot) = await world.AnotherGuardAsync(otherLot.Id);

        var lookup = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync(atOtherLot));

        Assert.Equal(ScanDirection.In, lookup.Direction);
        Assert.Null(lookup.BlockReason);
        Assert.Equal((trip.Id, world.Lot.Id, world.GuardUser.Id), (lookup.OpenTrip!.Id, lookup.OpenTrip.OriginLot.Id, lookup.OpenTrip.StartedBy.Id));
        Assert.Equal(otherLot.Id, lookup.YourLot.Id);
    }

    [Fact]
    public async Task Any_guard_ends_the_trip_and_the_vehicle_comes_back_to_their_lot()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var otherLot = await world.Admin.CreateLotAsync();
        var (otherGuard, atOtherLot) = await world.AnotherGuardAsync(otherLot.Id);

        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await world.EndAsync(trip.Id, atOtherLot));
        var again = await world.EndAsync(trip.Id);

        Assert.Equal(TripStatus.Ended, ended.Status);
        Assert.Equal((otherLot.Id, otherGuard.Id, false), (ended.ReturnLot!.Id, ended.EndedBy!.Id, ended.EndedByAdmin));
        Assert.True(ended.TotalSeconds >= 0);
        Assert.Empty(ended.Warnings);
        Assert.Null(ended.NextReminderAtUtc);
        await ApiAssert.ErrorAsync(again, HttpStatusCode.Conflict, ErrorCodes.TripNotActive);

        var vehicle = await world.AdminVehicleAsync(world.Vehicle.Id);
        Assert.Equal((VehicleStatus.Available, otherLot.Id), (vehicle.Status, vehicle.CurrentLot!.Id));

        // The vehicle can go out again, now as an Out scan.
        var next = await ApiAssert.OkAsync<VehicleLookupResponse>(await world.LookupAsync(atOtherLot));
        Assert.Equal(ScanDirection.Out, next.Direction);
    }

    [Fact]
    public async Task Returning_to_a_full_lot_is_allowed_with_a_warning()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var fullLot = await world.Admin.CreateLotAsync(totalCapacity: 0);
        var (_, atFullLot) = await world.AnotherGuardAsync(fullLot.Id);

        var ended = await ApiAssert.OkAsync<TripDetailResponse>(await world.EndAsync(trip.Id, atFullLot));

        Assert.Equal(TripStatus.Ended, ended.Status);
        Assert.Equal(ErrorCodes.LotFull, Assert.Single(ended.Warnings).Code);
    }

    [Fact]
    public async Task Ending_an_unknown_trip_is_not_found_and_admins_cannot_scan_In()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();

        await ApiAssert.ErrorAsync(await world.EndAsync(int.MaxValue), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await world.EndAsync(trip.Id, world.Admin), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task My_trips_lists_what_I_sent_out_still_out_today_and_what_I_brought_in_today()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (_, colleague) = await world.AnotherGuardAsync();
        var yesterday = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        var yesterdayIn = await world.StartedTripAsync(colleague, await world.AnotherVehicleAsync());
        (await world.EndAsync(yesterdayIn.Id)).EnsureSuccessStatusCode();
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == yesterday.Id || t.Id == yesterdayIn.Id)
            .ExecuteUpdateAsync(s => s
                .SetProperty(t => t.StartedAtUtc, t => t.StartedAtUtc.AddDays(-1))
                .SetProperty(t => t.EndedAtUtc, t => t.EndedAtUtc == null ? null : t.EndedAtUtc.Value.AddDays(-1))));
        var open = await world.StartedTripAsync();
        var done = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        (await world.EndAsync(done.Id, colleague)).EnsureSuccessStatusCode(); // brought in by someone else: still my Out
        var theirs = await world.StartedTripAsync(colleague, await world.AnotherVehicleAsync());

        var mine = await ApiAssert.OkAsync<GuardTripsResponse>(await world.Guard.GetAsync("/api/v1/trips/mine"));

        Assert.Equal([open.Id, yesterday.Id], mine.Open.Select(t => t.Id)); // Total Out: still out, from any day
        Assert.Equal([done.Id, open.Id], mine.OutToday.Select(t => t.Id)); // Today's Out: sent out today, out or back
        Assert.Empty(mine.InToday); // yesterday's In doesn't count today
        Assert.Equal([done.Id], mine.EndedToday.Select(t => t.Id)); // kept for DM Guard 2.0.0
        Assert.Equal(
            [(GuardAction.Out, done.Id), (GuardAction.Out, open.Id), (GuardAction.In, yesterdayIn.Id), (GuardAction.Out, yesterday.Id)],
            mine.Recent.Select(a => (a.Action, a.Trip.Id)));
        var colleagues = await ApiAssert.OkAsync<GuardTripsResponse>(await colleague.GetAsync("/api/v1/trips/mine"));
        Assert.Equal([theirs.Id], colleagues.OutToday.Select(t => t.Id));
        Assert.Equal([done.Id], colleagues.InToday.Select(t => t.Id)); // they brought my trip in
        Assert.Equal([(GuardAction.Out, theirs.Id), (GuardAction.In, done.Id)], colleagues.Recent.Take(2).Select(a => (a.Action, a.Trip.Id)));

        await ApiAssert.ErrorAsync(await world.Guard.GetAsync($"/api/v1/trips/{theirs.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        Assert.Equal(HttpStatusCode.OK, (await colleague.GetAsync($"/api/v1/trips/{done.Id}")).StatusCode); // they ended it
        await ApiAssert.ErrorAsync(await world.Guard.GetAsync("/api/v1/trips"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task Admins_filter_trips_by_the_guard_who_started_or_ended_them()
    {
        var world = await TripWorld.CreateAsync(factory);
        var started = await world.StartedTripAsync();
        var (otherUser, other) = await world.AnotherGuardAsync();
        var endedByOther = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        (await world.EndAsync(endedByOther.Id, other)).EnsureSuccessStatusCode();
        var startedByOther = await world.StartedTripAsync(other, await world.AnotherVehicleAsync());

        var list = await ApiAssert.OkAsync<PagedResult<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/trips?guardId={otherUser.Id}"));

        Assert.Equal([startedByOther.Id, endedByOther.Id], list.Items.Select(t => t.Id));
        Assert.DoesNotContain(started.Id, list.Items.Select(t => t.Id));
    }

    [Fact]
    public async Task Live_view_lists_overdue_trips_first_and_is_for_admins()
    {
        var world = await TripWorld.CreateAsync(factory);
        var onTime = await world.StartedTripAsync();
        var late = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == late.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.NextReminderAtUtc, DateTime.UtcNow.AddMinutes(-1))));

        var live = await ApiAssert.OkAsync<List<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/trips/live?lotId={world.Lot.Id}"));

        Assert.Equal([late.Id, onTime.Id], live.Select(t => t.Id));
        Assert.Equal([true, false], live.Select(t => t.IsOverdue));
        await ApiAssert.ErrorAsync(await world.Guard.GetAsync("/api/v1/trips/live"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }
}
