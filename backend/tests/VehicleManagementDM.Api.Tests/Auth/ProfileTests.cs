using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Tests.Files;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Auth;

/// <summary>Profiles (roadmap part 6): own profile, an admin's view of staff and admins, admin photos.</summary>
[Collection(ApiCollection.Name)]
public sealed class ProfileTests(ApiFactory factory)
{
    [Fact]
    public async Task Profiles_show_activity_latest_items_and_the_app_in_use_for_staff_and_admins()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (adminUser, admin) = await NewAdminAsync();
        world.Staff.DefaultRequestHeaders.Add(AppVersionGate.Header, "1.1.0+2005");

        // The driver asks for help on a trip; the admin dismisses it, then ends the trip.
        var trip = await world.StartedTripAsync();
        var request = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await world.Staff.PostAsJsonAsync(
            $"/api/v1/trips/{trip.Id}/requests", new { kind = "ChangeDriver", reason = "Feeling unwell" }))).Requests);
        (await admin.PostAsJsonAsync($"/api/v1/trip-requests/{request.Id}/dismiss", new { note = "Please finish this one" })).EnsureSuccessStatusCode();
        (await admin.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/admin-end", new { note = "Forgot to end", vehicleLotId = world.Lot.Id }))
            .EnsureSuccessStatusCode();

        // Then the admin sends the driver on a transfer, which they start.
        var tight = await world.Admin.CreateLotAsync(totalCapacity: 5);
        var moving = await world.AnotherVehicleAsync();
        var transfer = await ApiAssert.OkAsync<TransferResponse>(await admin.PostAsJsonAsync(
            "/api/v1/transfers", new { vehicleId = moving.Id, toLotId = tight.Id, driverId = world.StaffUser.Id, note = (string?)null }));
        (await world.Staff.PostAsync($"/api/v1/transfers/{transfer.Id}/depart", null)).EnsureSuccessStatusCode();

        var own = await ApiAssert.OkAsync<ProfileResponse>(await world.Staff.GetAsync("/api/v1/auth/me/profile"));

        Assert.Equal((world.StaffUser.Id, UserRole.Staff, true, true), (own.Id, own.Role, own.IsActive, own.IsBusy));
        Assert.Equal(world.StaffUser.CreatedAtUtc, own.MemberSinceUtc);
        Assert.Equal("1.1.0", own.AppVersion);
        Assert.NotNull(own.LastSeenAtUtc);
        Assert.Null(own.Lockout); // never on one's own profile
        Assert.Equal((1, 1, 1), (own.ThisMonth.Trips, own.ThisMonth.Transfers, own.ThisMonth.Requests));
        Assert.Equal(own.ThisMonth with { Seconds = 0 }, own.AllTime with { Seconds = 0 });
        Assert.True(own.AllTime.Seconds >= own.ThisMonth.Seconds);
        Assert.Equal(trip.Id, Assert.Single(own.RecentTrips).Id);
        Assert.Equal(transfer.Id, Assert.Single(own.RecentTransfers).Id);

        // The admin's own: trips they closed, transfers they created, requests they answered (not hours).
        var mine = await ApiAssert.OkAsync<ProfileResponse>(await admin.GetAsync("/api/v1/auth/me/profile"));
        Assert.Equal((adminUser.Id, UserRole.Admin, false), (mine.Id, mine.Role, mine.IsBusy));
        Assert.Equal(new ProfileStats(1, 1, 0, 1), mine.ThisMonth);
        Assert.Equal(new ProfileStats(1, 1, 0, 1), mine.AllTime);
        Assert.Equal(trip.Id, Assert.Single(mine.RecentTrips).Id);
        Assert.Equal(transfer.Id, Assert.Single(mine.RecentTransfers).Id);

        // Seen by another admin, with the sign-in failures.
        (await factory.CreateApiClient().LoginAsync(world.StaffUser.LoginId, "Wrong-password-1")).Dispose();
        var seen = await ApiAssert.OkAsync<ProfileResponse>(await world.Admin.GetAsync($"/api/v1/staff/{world.StaffUser.Id}/profile"));
        Assert.Equal(new AccountLockout(1, null), seen.Lockout);
        Assert.Equal(own.ThisMonth.Trips, seen.ThisMonth.Trips);
        var seenAdmin = await ApiAssert.OkAsync<ProfileResponse>(await world.Admin.GetAsync($"/api/v1/admins/{adminUser.Id}/profile"));
        Assert.Equal(new AccountLockout(0, null), seenAdmin.Lockout);
        Assert.Equal(mine.ThisMonth, seenAdmin.ThisMonth);
        var ownDetail = await ApiAssert.OkAsync<ProfileResponse>(await admin.GetAsync($"/api/v1/admins/{adminUser.Id}/profile"));
        Assert.Null(ownDetail.Lockout); // an admin opening their own detail
    }

    [Fact]
    public async Task An_admin_is_credited_with_requests_they_answered_not_those_closed_by_ending_the_trip()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (adminUser, admin) = await NewAdminAsync();
        var older = await world.StartedTripAsync();
        (await world.Staff.PostAsJsonAsync($"/api/v1/trips/{older.Id}/requests", new { kind = "CancelRide", reason = "Job cancelled" }))
            .EnsureSuccessStatusCode();
        (await admin.PostAsJsonAsync($"/api/v1/trips/{older.Id}/admin-end", new { note = "Ended instead", vehicleLotId = world.Lot.Id }))
            .EnsureSuccessStatusCode(); // closes the open request: not an answer

        var newer = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        var request = Assert.Single((await ApiAssert.OkAsync<TripDetailResponse>(await world.Staff.PostAsJsonAsync(
            $"/api/v1/trips/{newer.Id}/requests", new { kind = "CancelRide", reason = "Customer cancelled" }))).Requests);
        (await admin.PostAsJsonAsync(
            $"/api/v1/trip-requests/{request.Id}/cancel-trip",
            new { category = "Other", note = "Cancelled as asked", vehicleLotId = world.Lot.Id })).EnsureSuccessStatusCode();

        var profile = await ApiAssert.OkAsync<ProfileResponse>(await admin.GetAsync("/api/v1/auth/me/profile"));

        Assert.Equal(new ProfileStats(2, 0, 0, 1), profile.AllTime);
        Assert.Equal([newer.Id, older.Id], profile.RecentTrips.Select(t => t.Id)); // newest closed first
        Assert.Equal(adminUser.Id, profile.Id);
    }

    [Fact]
    public async Task Last_seen_is_rewritten_at_most_every_5_minutes_once_per_person()
    {
        var user = await factory.CreateUserAsync(UserRole.Staff);
        var clock = new Clock(DateTimeOffset.UtcNow);
        var gate = new AppVersionGate(factory.Services.GetRequiredService<IServiceScopeFactory>(), clock, NullLogger<AppVersionGate>.Instance);
        Task<DateTime> SeenAsync() => factory.WithDbAsync((db, _) => db.UserAppVersions.Where(v => v.UserId == user.Id).Select(v => v.SeenAtUtc).SingleAsync());

        await Task.WhenAll(Enumerable.Range(0, 6).Select(_ => gate.RecordAsync(user.Id, "1.1.0", CancellationToken.None))); // parallel requests
        var first = await SeenAsync();

        clock.Now += TimeSpan.FromMinutes(4);
        await gate.RecordAsync(user.Id, "1.1.0", CancellationToken.None);
        Assert.Equal(first, await SeenAsync());

        clock.Now += TimeSpan.FromMinutes(1);
        await gate.RecordAsync(user.Id, "1.1.0", CancellationToken.None);
        Assert.True(await SeenAsync() > first);
    }

    private sealed class Clock(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;

        public override DateTimeOffset GetUtcNow() => Now;
    }

    [Fact]
    public async Task Profiles_of_others_are_for_admins_and_match_the_role()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (adminUser, _) = await NewAdminAsync();

        await ApiAssert.ErrorAsync(await world.Staff.GetAsync($"/api/v1/staff/{world.StaffUser.Id}/profile"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/admins/{world.StaffUser.Id}/profile"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/staff/{adminUser.Id}/profile"), HttpStatusCode.NotFound, ErrorCodes.NotFound);

        var fresh = await ApiAssert.OkAsync<ProfileResponse>(await world.Staff.GetAsync("/api/v1/auth/me/profile"));
        Assert.Equal(new ProfileStats(0, 0, 0, 0), fresh.AllTime);
        Assert.Empty(fresh.RecentTrips);
        Assert.Empty(fresh.RecentTransfers);
    }

    [Fact]
    public async Task An_admin_photo_can_be_set_and_shows_on_their_profile()
    {
        var admin = await factory.AdminClientAsync();
        var (adminUser, other) = await NewAdminAsync();

        await ApiAssert.ErrorAsync(
            await admin.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", new MultipartFormDataContent()), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        var updated = await ApiAssert.OkAsync<AdminResponse>(await admin.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", Photo()));

        Assert.NotNull(updated.PhotoUrl);
        Assert.Equal(updated.PhotoUrl, (await ApiAssert.OkAsync<ProfileResponse>(await other.GetAsync("/api/v1/auth/me/profile"))).PhotoUrl);
        Assert.Equal(HttpStatusCode.OK, (await other.GetAsync(updated.PhotoUrl)).StatusCode);
        var staff = await factory.StaffClientAsync();
        await ApiAssert.ErrorAsync(await staff.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", Photo()), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task Anyone_can_set_and_remove_their_own_photo_and_the_replaced_file_goes()
    {
        var admin = await factory.AdminClientAsync();
        var (staffUser, staff) = await TripWorld.NewStaffAsync(factory, admin);

        await ApiAssert.ErrorAsync(
            await staff.PutAsync("/api/v1/auth/me/photo", new MultipartFormDataContent()), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        var first = await ApiAssert.OkAsync<MeResponse>(await staff.PutAsync("/api/v1/auth/me/photo", Photo()));
        Assert.NotNull(first.PhotoUrl);
        Assert.Equal(first.PhotoUrl, (await ApiAssert.OkAsync<StaffResponse>(await admin.GetAsync($"/api/v1/staff/{staffUser.Id}"))).PhotoUrl);

        // A new photo replaces the old file.
        var second = await ApiAssert.OkAsync<MeResponse>(await staff.PutAsync("/api/v1/auth/me/photo", Photo()));
        Assert.NotEqual(first.PhotoUrl, second.PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(first.PhotoUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await admin.GetAsync(second.PhotoUrl)).StatusCode);

        // Removing clears it and deletes the file; removing again is harmless.
        Assert.Null((await ApiAssert.OkAsync<MeResponse>(await staff.DeleteAsync("/api/v1/auth/me/photo"))).PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(second.PhotoUrl)).StatusCode);
        Assert.Null((await ApiAssert.OkAsync<MeResponse>(await staff.DeleteAsync("/api/v1/auth/me/photo"))).PhotoUrl);

        // Admins use the same endpoint from their own profile.
        var (_, other) = await NewAdminAsync();
        Assert.NotNull((await ApiAssert.OkAsync<MeResponse>(await other.PutAsync("/api/v1/auth/me/photo", Photo()))).PhotoUrl);
    }

    [Fact]
    public async Task Admins_can_remove_staff_and_admin_photos_and_staff_cannot()
    {
        var admin = await factory.AdminClientAsync();
        var (staffUser, staff) = await TripWorld.NewStaffAsync(factory, admin);
        var (adminUser, _) = await NewAdminAsync();
        var staffPhoto = (await ApiAssert.OkAsync<StaffResponse>(await admin.PutAsync($"/api/v1/staff/{staffUser.Id}/photo", Photo()))).PhotoUrl;
        Assert.NotNull((await ApiAssert.OkAsync<AdminResponse>(await admin.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", Photo()))).PhotoUrl);

        await ApiAssert.ErrorAsync(await staff.DeleteAsync($"/api/v1/staff/{staffUser.Id}/photo"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await staff.DeleteAsync($"/api/v1/admins/{adminUser.Id}/photo"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);

        Assert.Null((await ApiAssert.OkAsync<StaffResponse>(await admin.DeleteAsync($"/api/v1/staff/{staffUser.Id}/photo"))).PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(staffPhoto)).StatusCode);
        Assert.Null((await ApiAssert.OkAsync<AdminResponse>(await admin.DeleteAsync($"/api/v1/admins/{adminUser.Id}/photo"))).PhotoUrl);

        // The role in the path must match the account.
        await ApiAssert.ErrorAsync(await admin.DeleteAsync($"/api/v1/staff/{adminUser.Id}/photo"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
    }

    private async Task<(AdminResponse User, HttpClient Client)> NewAdminAsync()
    {
        var admin = await factory.AdminClientAsync();
        var created = await ApiAssert.OkAsync<AdminResponse>(await admin.PostAsJsonAsync("/api/v1/admins", new
        {
            fullName = "Profile Admin",
            mobile = "+971500000031",
            email = (string?)null,
            password = ApiFactory.DefaultPassword,
        }));
        var client = factory.CreateApiClient();
        (await client.LoginAsync(created.LoginId, ApiFactory.DefaultPassword)).EnsureSuccessStatusCode();
        return (created, client);
    }

    private static MultipartFormDataContent Photo()
    {
        var file = new ByteArrayContent(FileStoreTests.Png);
        file.Headers.ContentType = new MediaTypeHeaderValue("image/png");
        return new MultipartFormDataContent { { file, "file", "me.png" } };
    }
}
