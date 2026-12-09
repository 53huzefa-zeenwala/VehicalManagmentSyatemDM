using System.Net;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Settings;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.MasterData;

/// <summary>Guards, admins and settings (STF-01..02, AUTH-03..07, SET-01, D-011, D-037).</summary>
[Collection(ApiCollection.Name)]
public sealed class AccountTests(ApiFactory factory)
{
    [Fact]
    public async Task New_guard_gets_a_DM_id_and_their_lot_and_can_sign_in()
    {
        var admin = await factory.AdminClientAsync();

        var guard = await admin.CreateGuardAsync();
        var client = factory.CreateApiClient();
        var me = await ApiAssert.OkAsync<MeResponse>(await client.LoginAsync(guard.LoginId, ApiFactory.DefaultPassword));

        Assert.Matches(new Regex(@"^DM\d{2}\d{5}$"), guard.LoginId);
        Assert.Equal(guard.Id, me.Id);
        Assert.Equal(guard.Lot!.Id, me.Lot!.Id);
        var found = await ApiAssert.OkAsync<PagedResult<GuardResponse>>(await admin.GetAsync($"/api/v1/guards?search={guard.LoginId}"));
        Assert.Equal([guard.Id], found.Items.Select(s => s.Id));
    }

    [Fact]
    public async Task Updating_a_guard_changes_details_and_lot_and_checks_the_row_version()
    {
        var admin = await factory.AdminClientAsync();
        var guard = await admin.CreateGuardAsync();
        var newLot = await admin.CreateLotAsync();

        var updated = await ApiAssert.OkAsync<GuardResponse>(await admin.PutAsJsonAsync($"/api/v1/guards/{guard.Id}", new
        {
            fullName = guard.FullName,
            mobile = "+971500000099",
            lotId = newLot.Id,
            rowVersion = guard.RowVersion,
        }));
        var stale = await admin.PutAsJsonAsync($"/api/v1/guards/{guard.Id}", new
        {
            fullName = guard.FullName,
            mobile = guard.Mobile,
            lotId = guard.Lot!.Id,
            rowVersion = guard.RowVersion,
        });

        Assert.Equal(("+971500000099", newLot.Id), (updated.Mobile, updated.Lot!.Id));
        await ApiAssert.ErrorAsync(stale, HttpStatusCode.Conflict, ErrorCodes.ConcurrencyConflict);
    }

    [Fact]
    public async Task A_guard_cannot_be_put_at_an_inactive_or_missing_lot()
    {
        var admin = await factory.AdminClientAsync();
        var lot = await admin.CreateLotAsync();
        (await admin.PutAsJsonAsync($"/api/v1/lots/{lot.Id}/status", new { isActive = false, rowVersion = lot.RowVersion })).EnsureSuccessStatusCode();

        var atInactive = await admin.PostAsJsonAsync("/api/v1/guards", new
        {
            fullName = MasterDataHelpers.Unique("Guard"),
            mobile = "+971500000098",
            lotId = lot.Id,
            password = ApiFactory.DefaultPassword,
        });
        var atMissing = await admin.PostAsJsonAsync("/api/v1/guards", new
        {
            fullName = MasterDataHelpers.Unique("Guard"),
            mobile = "+971500000097",
            lotId = int.MaxValue,
            password = ApiFactory.DefaultPassword,
        });

        await ApiAssert.ErrorAsync(atInactive, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
        await ApiAssert.ErrorAsync(atMissing, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed);
    }

    [Fact]
    public async Task Deactivating_a_guard_ends_their_session_at_once_and_is_audited()
    {
        var admin = await factory.AdminClientAsync();
        var guard = await admin.CreateGuardAsync();
        var phone = factory.CreateApiClient();
        (await phone.LoginAsync(guard.LoginId, ApiFactory.DefaultPassword)).EnsureSuccessStatusCode();
        (await phone.PutAsJsonAsync("/api/v1/devices/push-token", new { token = $"fcm-{Guid.NewGuid():N}" })).EnsureSuccessStatusCode();

        var result = await ApiAssert.OkAsync<GuardResponse>(await admin.PutAsJsonAsync($"/api/v1/guards/{guard.Id}/status", new { isActive = false, rowVersion = guard.RowVersion }));

        Assert.False(result.IsActive);
        await ApiAssert.ErrorAsync(await phone.GetAsync("/api/v1/auth/me"), HttpStatusCode.Unauthorized, ErrorCodes.AccountDeactivated);
        var actions = await factory.WithDbAsync((db, _) =>
            db.AuditLogs.AsNoTracking().Where(a => a.EntityType == "User" && a.EntityId == guard.Id).Select(a => a.Action).ToListAsync());
        Assert.Contains("Deactivate", actions);
        Assert.Equal(0, await PhonesOfAsync(guard.Id)); // no more pushes to that phone (D-061)
    }

    [Fact]
    public async Task Password_reset_ends_sessions_and_is_audited_without_the_password()
    {
        var admin = await factory.AdminClientAsync();
        var guard = await admin.CreateGuardAsync();
        var phone = factory.CreateApiClient();
        (await phone.LoginAsync(guard.LoginId, ApiFactory.DefaultPassword)).EnsureSuccessStatusCode();
        (await phone.PutAsJsonAsync("/api/v1/devices/push-token", new { token = $"fcm-{Guid.NewGuid():N}" })).EnsureSuccessStatusCode();

        var reset = await admin.PostAsJsonAsync($"/api/v1/guards/{guard.Id}/reset-password", new { newPassword = "Reset-Pass-123" });

        Assert.Equal(HttpStatusCode.NoContent, reset.StatusCode);
        await ApiAssert.ErrorAsync(await phone.GetAsync("/api/v1/auth/me"), HttpStatusCode.Unauthorized, ErrorCodes.Unauthenticated);
        Assert.Equal(HttpStatusCode.OK, (await factory.CreateApiClient().LoginAsync(guard.LoginId, "Reset-Pass-123")).StatusCode);
        var audit = await factory.WithDbAsync((db, _) =>
            db.AuditLogs.AsNoTracking().SingleAsync(a => a.EntityType == "User" && a.EntityId == guard.Id && a.Action == "PasswordReset"));
        Assert.Null(audit.BeforeJson);
        Assert.Null(audit.AfterJson);
        Assert.Equal(0, await PhonesOfAsync(guard.Id));
    }

    private Task<int> PhonesOfAsync(int userId) =>
        factory.WithDbAsync((db, _) => db.DeviceTokens.CountAsync(t => t.UserId == userId));

    [Fact]
    public async Task Admins_get_ADM_ids_and_cannot_deactivate_themselves()
    {
        var admin = await factory.AdminClientAsync();
        var me = await ApiAssert.OkAsync<MeResponse>(await admin.GetAsync("/api/v1/auth/me"));
        var self = await ApiAssert.OkAsync<AdminResponse>(await admin.GetAsync($"/api/v1/admins/{me.Id}"));

        var created = await ApiAssert.OkAsync<AdminResponse>(await admin.PostAsJsonAsync("/api/v1/admins", new
        {
            fullName = MasterDataHelpers.Unique("Admin"),
            mobile = "+971500000040",
            password = "Second-Admin-1",
        }));
        var selfDeactivate = await admin.PutAsJsonAsync($"/api/v1/admins/{me.Id}/status", new { isActive = false, rowVersion = self.RowVersion });

        Assert.Matches(new Regex(@"^ADM\d{2}\d{5}$"), created.LoginId);
        await ApiAssert.ErrorAsync(selfDeactivate, HttpStatusCode.Conflict, ErrorCodes.CannotDeactivateSelf);
    }

    [Fact]
    public async Task Guard_id_prefix_setting_applies_to_new_guards_and_ADM_is_reserved()
    {
        var admin = await factory.AdminClientAsync();
        var settings = await ApiAssert.OkAsync<SettingsResponse>(await admin.GetAsync("/api/v1/settings"));
        try
        {
            var reserved = await admin.PutAsJsonAsync("/api/v1/settings", new { guardIdPrefix = "adm", rowVersion = settings.RowVersion });
            await ApiAssert.ErrorAsync(reserved, HttpStatusCode.BadRequest, ErrorCodes.InvalidIdPrefix);

            settings = await ApiAssert.OkAsync<SettingsResponse>(await admin.PutAsJsonAsync(
                "/api/v1/settings", new { guardIdPrefix = "xy", rowVersion = settings.RowVersion }));
            var guard = await admin.CreateGuardAsync();

            Assert.Equal(("XY", 30), (settings.GuardIdPrefix, settings.ReminderRepeatMinutes));
            Assert.StartsWith("XY", guard.LoginId);
        }
        finally
        {
            var current = await ApiAssert.OkAsync<SettingsResponse>(await admin.GetAsync("/api/v1/settings"));
            (await admin.PutAsJsonAsync("/api/v1/settings", new { guardIdPrefix = "DM", rowVersion = current.RowVersion })).EnsureSuccessStatusCode();
        }
    }
}
