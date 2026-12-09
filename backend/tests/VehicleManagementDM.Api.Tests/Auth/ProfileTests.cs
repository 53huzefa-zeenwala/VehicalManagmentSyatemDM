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
using VehicleManagementDM.Api.Tests.Files;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Auth;

/// <summary>Profiles (roadmap part 6): own profile, an admin's view of guards and admins, photos.</summary>
[Collection(ApiCollection.Name)]
public sealed class ProfileTests(ApiFactory factory)
{
    [Fact]
    public async Task Profiles_show_the_lot_activity_latest_trips_and_the_app_in_use_for_guards_and_admins()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (adminUser, admin) = await NewAdminAsync();
        var (colleagueUser, colleague) = await world.AnotherGuardAsync();
        world.Guard.DefaultRequestHeaders.Add(AppVersionGate.Header, "2.0.0+3001");

        // The guard sends two vehicles out; a colleague scans one In, an admin ends the other.
        var scannedIn = await world.StartedTripAsync();
        var forgotten = await world.StartedTripAsync(vehicle: await world.AnotherVehicleAsync());
        (await world.EndAsync(scannedIn.Id, colleague)).EnsureSuccessStatusCode();
        (await admin.PostAsJsonAsync($"/api/v1/trips/{forgotten.Id}/admin-end", new { note = "Never scanned in", vehicleLotId = world.Lot.Id }))
            .EnsureSuccessStatusCode();

        var own = await ApiAssert.OkAsync<ProfileResponse>(await world.Guard.GetAsync("/api/v1/auth/me/profile"));

        Assert.Equal((world.GuardUser.Id, UserRole.Guard, true, world.Lot.Id), (own.Id, own.Role, own.IsActive, own.Lot!.Id));
        Assert.Equal(world.GuardUser.CreatedAtUtc, own.MemberSinceUtc);
        Assert.Equal("2.0.0", own.AppVersion);
        Assert.NotNull(own.LastSeenAtUtc);
        Assert.Null(own.Lockout); // never on one's own profile
        Assert.Equal(new ProfileStats(2, 0), own.ThisMonth);
        Assert.Equal(own.ThisMonth, own.AllTime);
        Assert.Equal([forgotten.Id, scannedIn.Id], own.RecentTrips.Select(t => t.Id));

        var colleagueProfile = await ApiAssert.OkAsync<ProfileResponse>(await world.Admin.GetAsync($"/api/v1/guards/{colleagueUser.Id}/profile"));
        Assert.Equal(new ProfileStats(0, 1), colleagueProfile.ThisMonth);
        Assert.Equal(scannedIn.Id, Assert.Single(colleagueProfile.RecentTrips).Id);

        // The admin's own: trips they ended.
        var mine = await ApiAssert.OkAsync<ProfileResponse>(await admin.GetAsync("/api/v1/auth/me/profile"));
        Assert.Equal((adminUser.Id, UserRole.Admin, null), (mine.Id, mine.Role, mine.Lot));
        Assert.Equal(new ProfileStats(0, 1), mine.AllTime);
        Assert.Equal(forgotten.Id, Assert.Single(mine.RecentTrips).Id);

        // Seen by another admin, with the sign-in failures.
        (await factory.CreateApiClient().LoginAsync(world.GuardUser.LoginId, "Wrong-password-1")).Dispose();
        var seen = await ApiAssert.OkAsync<ProfileResponse>(await world.Admin.GetAsync($"/api/v1/guards/{world.GuardUser.Id}/profile"));
        Assert.Equal(new AccountLockout(1, null), seen.Lockout);
        Assert.Equal(own.ThisMonth, seen.ThisMonth);
        var seenAdmin = await ApiAssert.OkAsync<ProfileResponse>(await world.Admin.GetAsync($"/api/v1/admins/{adminUser.Id}/profile"));
        Assert.Equal(new AccountLockout(0, null), seenAdmin.Lockout);
        Assert.Equal(mine.ThisMonth, seenAdmin.ThisMonth);
        var ownDetail = await ApiAssert.OkAsync<ProfileResponse>(await admin.GetAsync($"/api/v1/admins/{adminUser.Id}/profile"));
        Assert.Null(ownDetail.Lockout); // an admin opening their own detail
    }

    [Fact]
    public async Task Last_seen_is_rewritten_at_most_every_5_minutes_once_per_person()
    {
        var user = await factory.CreateUserAsync(UserRole.Guard);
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

        await ApiAssert.ErrorAsync(await world.Guard.GetAsync($"/api/v1/guards/{world.GuardUser.Id}/profile"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/admins/{world.GuardUser.Id}/profile"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/guards/{adminUser.Id}/profile"), HttpStatusCode.NotFound, ErrorCodes.NotFound);

        var fresh = await ApiAssert.OkAsync<ProfileResponse>(await world.Guard.GetAsync("/api/v1/auth/me/profile"));
        Assert.Equal(new ProfileStats(0, 0), fresh.AllTime);
        Assert.Empty(fresh.RecentTrips);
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
        var guard = await factory.GuardClientAsync();
        await ApiAssert.ErrorAsync(await guard.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", Photo()), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
    }

    [Fact]
    public async Task Anyone_can_set_and_remove_their_own_photo_and_the_replaced_file_goes()
    {
        var admin = await factory.AdminClientAsync();
        var (guardUser, guard) = await TripWorld.NewGuardAsync(factory, admin, (await admin.CreateLotAsync()).Id);

        await ApiAssert.ErrorAsync(
            await guard.PutAsync("/api/v1/auth/me/photo", new MultipartFormDataContent()), HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        var first = await ApiAssert.OkAsync<MeResponse>(await guard.PutAsync("/api/v1/auth/me/photo", Photo()));
        Assert.NotNull(first.PhotoUrl);
        Assert.Equal(first.PhotoUrl, (await ApiAssert.OkAsync<GuardResponse>(await admin.GetAsync($"/api/v1/guards/{guardUser.Id}"))).PhotoUrl);

        // A new photo replaces the old file.
        var second = await ApiAssert.OkAsync<MeResponse>(await guard.PutAsync("/api/v1/auth/me/photo", Photo()));
        Assert.NotEqual(first.PhotoUrl, second.PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(first.PhotoUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await admin.GetAsync(second.PhotoUrl)).StatusCode);

        // Removing clears it and deletes the file; removing again is harmless.
        Assert.Null((await ApiAssert.OkAsync<MeResponse>(await guard.DeleteAsync("/api/v1/auth/me/photo"))).PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(second.PhotoUrl)).StatusCode);
        Assert.Null((await ApiAssert.OkAsync<MeResponse>(await guard.DeleteAsync("/api/v1/auth/me/photo"))).PhotoUrl);

        // Admins use the same endpoint from their own profile.
        var (_, other) = await NewAdminAsync();
        Assert.NotNull((await ApiAssert.OkAsync<MeResponse>(await other.PutAsync("/api/v1/auth/me/photo", Photo()))).PhotoUrl);
    }

    [Fact]
    public async Task Admins_can_remove_guard_and_admin_photos_and_guards_cannot()
    {
        var admin = await factory.AdminClientAsync();
        var (guardUser, guard) = await TripWorld.NewGuardAsync(factory, admin, (await admin.CreateLotAsync()).Id);
        var (adminUser, _) = await NewAdminAsync();
        var guardPhoto = (await ApiAssert.OkAsync<GuardResponse>(await admin.PutAsync($"/api/v1/guards/{guardUser.Id}/photo", Photo()))).PhotoUrl;
        Assert.NotNull((await ApiAssert.OkAsync<AdminResponse>(await admin.PutAsync($"/api/v1/admins/{adminUser.Id}/photo", Photo()))).PhotoUrl);

        await ApiAssert.ErrorAsync(await guard.DeleteAsync($"/api/v1/guards/{guardUser.Id}/photo"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await guard.DeleteAsync($"/api/v1/admins/{adminUser.Id}/photo"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);

        Assert.Null((await ApiAssert.OkAsync<GuardResponse>(await admin.DeleteAsync($"/api/v1/guards/{guardUser.Id}/photo"))).PhotoUrl);
        Assert.Equal(HttpStatusCode.NotFound, (await admin.GetAsync(guardPhoto)).StatusCode);
        Assert.Null((await ApiAssert.OkAsync<AdminResponse>(await admin.DeleteAsync($"/api/v1/admins/{adminUser.Id}/photo"))).PhotoUrl);

        // The role in the path must match the account.
        await ApiAssert.ErrorAsync(await admin.DeleteAsync($"/api/v1/guards/{adminUser.Id}/photo"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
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
