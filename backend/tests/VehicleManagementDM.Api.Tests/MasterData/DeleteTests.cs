using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Reports;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Features.VehicleCategories;
using VehicleManagementDM.Api.Features.Vehicles.Dtos;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.MasterData;

/// <summary>
/// Deleting vehicles, lots, categories, guards and admins (D-082) and vehicle types (D-091): gone from lists, pickers, lookups and sign-in, kept
/// by name in trips and the audit log; names, plates and codes reusable.
/// </summary>
[Collection(ApiCollection.Name)]
public sealed class DeleteTests(ApiFactory factory)
{
    // ----- Vehicles -----

    [Fact]
    public async Task A_deleted_vehicle_leaves_lists_scans_and_its_lot_but_its_trips_keep_it()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        (await world.EndAsync(trip.Id)).EnsureSuccessStatusCode();
        var before = await ApiAssert.OkAsync<LotResponse>(await world.Admin.GetAsync($"/api/v1/lots/{world.Lot.Id}"));
        var vehicle = world.Vehicle;

        var response = await world.Admin.DeleteAsync($"/api/v1/vehicles/{vehicle.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/vehicles/{vehicle.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await world.Admin.DeleteAsync($"/api/v1/vehicles/{vehicle.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await world.Admin.PutAsJsonAsync($"/api/v1/vehicles/{vehicle.Id}/status", new { status = "Available", rowVersion = vehicle.RowVersion }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        var listed = await ApiAssert.OkAsync<PagedResult<VehicleResponse>>(await world.Admin.GetAsync($"/api/v1/vehicles?typeId={world.Type.Id}"));
        Assert.DoesNotContain(listed.Items, v => v.Id == vehicle.Id);
        await ApiAssert.ErrorAsync(await world.LookupAsync(), HttpStatusCode.NotFound, ErrorCodes.VehicleNotFound);
        await ApiAssert.ErrorAsync(
            await world.Guard.GetAsync($"/api/v1/vehicles/lookup?registration={Uri.EscapeDataString(vehicle.RegistrationNumber)}"),
            HttpStatusCode.NotFound,
            ErrorCodes.VehicleNotFound);
        await ApiAssert.ErrorAsync(await world.StartAsync(), HttpStatusCode.NotFound, ErrorCodes.VehicleNotFound);

        var after = await ApiAssert.OkAsync<LotResponse>(await world.Admin.GetAsync($"/api/v1/lots/{world.Lot.Id}"));
        Assert.Equal(before.Total.Occupied - 1, after.Total.Occupied);
        var parking = await ApiAssert.OkAsync<ParkingResponse>(await world.Admin.GetAsync("/api/v1/parking"));
        Assert.DoesNotContain(parking.NotAtLot.Concat(parking.Lots.SelectMany(l => l.Vehicles)), v => v.Id == vehicle.Id);

        var detail = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal(vehicle.RegistrationNumber, detail.Vehicle.RegistrationNumber);
        var trips = await ApiAssert.OkAsync<PagedResult<TripSummaryResponse>>(await world.Admin.GetAsync($"/api/v1/trips?vehicleId={vehicle.Id}"));
        Assert.Equal(vehicle.RegistrationNumber, Assert.Single(trips.Items).Vehicle.RegistrationNumber);

        var audit = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "Vehicle" && a.EntityId == vehicle.Id)
            .OrderByDescending(a => a.Id)
            .FirstAsync());
        Assert.Equal("Delete", audit.Action);
    }

    [Fact]
    public async Task A_registration_number_can_be_reused_after_its_vehicle_is_deleted()
    {
        var admin = await factory.AdminClientAsync();
        var (_, type) = await admin.CreateTypeAsync();
        var old = await admin.CreateVehicleAsync(type.Id, null);
        (await admin.DeleteAsync($"/api/v1/vehicles/{old.Id}")).EnsureSuccessStatusCode();

        var reused = await admin.CreateVehicleAsync(type.Id, null, old.RegistrationNumber.ToLowerInvariant());

        Assert.NotEqual(old.Id, reused.Id);
        Assert.Equal(old.RegistrationNumber, reused.RegistrationNumber);
        var duplicate = await admin.PostAsJsonAsync("/api/v1/vehicles", new
        {
            registrationNumber = old.RegistrationNumber,
            vehicleTypeId = type.Id,
            brand = "B",
            model = "M",
            colour = "C",
        });
        await ApiAssert.ErrorAsync(duplicate, HttpStatusCode.Conflict, ErrorCodes.DuplicateValue);
    }

    [Fact]
    public async Task A_vehicle_out_on_a_trip_cannot_be_deleted()
    {
        var world = await TripWorld.CreateAsync(factory);
        await world.StartedTripAsync();

        var response = await world.Admin.DeleteAsync($"/api/v1/vehicles/{world.Vehicle.Id}");

        var body = await ApiAssert.ErrorAsync(response, HttpStatusCode.Conflict, ErrorCodes.VehicleOnTrip);
        Assert.Contains(world.Vehicle.RegistrationNumber, body.Detail);
        Assert.Equal(HttpStatusCode.OK, (await world.Admin.GetAsync($"/api/v1/vehicles/{world.Vehicle.Id}")).StatusCode);
    }

    [Fact]
    public async Task Deleting_needs_an_admin_and_an_existing_record()
    {
        var world = await TripWorld.CreateAsync(factory);

        await ApiAssert.ErrorAsync(await world.Guard.DeleteAsync($"/api/v1/vehicles/{world.Vehicle.Id}"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await world.Guard.DeleteAsync($"/api/v1/lots/{world.Lot.Id}"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        await ApiAssert.ErrorAsync(await world.Guard.DeleteAsync($"/api/v1/vehicle-types/{world.Type.Id}"), HttpStatusCode.Forbidden, ErrorCodes.Forbidden);
        foreach (var path in new[] { "vehicles", "lots", "vehicle-categories", "vehicle-types", "guards", "admins" })
        {
            await ApiAssert.ErrorAsync(await world.Admin.DeleteAsync($"/api/v1/{path}/{int.MaxValue}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        }
    }

    // ----- Lots -----

    [Fact]
    public async Task A_lot_with_vehicles_cannot_be_deleted_and_keeps_its_guards()
    {
        var admin = await factory.AdminClientAsync();
        var (_, type) = await admin.CreateTypeAsync();
        var lot = await admin.CreateLotAsync();
        var guard = await admin.CreateGuardAsync(lot.Id);
        await admin.CreateVehicleAsync(type.Id, lot.Id);

        var one = await ApiAssert.ErrorAsync(await admin.DeleteAsync($"/api/v1/lots/{lot.Id}"), HttpStatusCode.Conflict, ErrorCodes.LotInUse);
        await admin.CreateVehicleAsync(type.Id, lot.Id);
        var two = await ApiAssert.ErrorAsync(await admin.DeleteAsync($"/api/v1/lots/{lot.Id}"), HttpStatusCode.Conflict, ErrorCodes.LotInUse);

        Assert.Contains("still has 1 vehicle. Move it", one.Detail);
        Assert.Contains("still has 2 vehicles. Move them", two.Detail);
        var after = await ApiAssert.OkAsync<GuardResponse>(await admin.GetAsync($"/api/v1/guards/{guard.Id}"));
        Assert.Equal(lot.Id, after.Lot?.Id);
    }

    [Fact]
    public async Task Deleting_a_lot_leaves_its_guards_without_a_lot_until_an_admin_sets_one()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var otherLot = await world.Admin.CreateLotAsync();
        (await world.Admin.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/admin-end", new { note = "Returned elsewhere", vehicleLotId = otherLot.Id })).EnsureSuccessStatusCode();
        var inactive = await world.Admin.CreateGuardAsync(world.Lot.Id);
        (await world.Admin.PutAsJsonAsync($"/api/v1/guards/{inactive.Id}/status", new { isActive = false, rowVersion = inactive.RowVersion })).EnsureSuccessStatusCode();
        var elsewhere = await world.Admin.CreateGuardAsync(otherLot.Id);

        var response = await world.Admin.DeleteAsync($"/api/v1/lots/{world.Lot.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        var guard = await ApiAssert.OkAsync<GuardResponse>(await world.Admin.GetAsync($"/api/v1/guards/{world.GuardUser.Id}"));
        Assert.True(guard.IsActive);
        Assert.Null(guard.Lot);
        Assert.Null((await ApiAssert.OkAsync<GuardResponse>(await world.Admin.GetAsync($"/api/v1/guards/{inactive.Id}"))).Lot);
        Assert.Equal(otherLot.Id, (await ApiAssert.OkAsync<GuardResponse>(await world.Admin.GetAsync($"/api/v1/guards/{elsewhere.Id}"))).Lot?.Id);

        // Still signed in, but nothing to scan at.
        Assert.Null((await ApiAssert.OkAsync<MeResponse>(await world.Guard.GetAsync("/api/v1/auth/me"))).Lot);
        await ApiAssert.ErrorAsync(await world.LookupAsync(), HttpStatusCode.Conflict, ErrorCodes.GuardHasNoLot);

        var audit = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "User" && a.EntityId == guard.Id)
            .OrderByDescending(a => a.Id)
            .FirstAsync());
        Assert.Equal("Update", audit.Action);

        (await world.Admin.PutAsJsonAsync($"/api/v1/guards/{guard.Id}", new
        {
            fullName = guard.FullName,
            mobile = guard.Mobile,
            lotId = otherLot.Id,
            rowVersion = guard.RowVersion,
        })).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.OK, (await world.LookupAsync()).StatusCode);
    }

    [Fact]
    public async Task A_deleted_lot_leaves_lists_and_pickers_its_code_is_reusable_and_trips_keep_its_name()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        var otherLot = await world.Admin.CreateLotAsync();
        (await world.Admin.PostAsJsonAsync($"/api/v1/trips/{trip.Id}/admin-end", new { note = "Returned elsewhere", vehicleLotId = otherLot.Id })).EnsureSuccessStatusCode();
        var guard = await ApiAssert.OkAsync<GuardResponse>(await world.Admin.GetAsync($"/api/v1/guards/{world.GuardUser.Id}"));
        (await world.Admin.PutAsJsonAsync($"/api/v1/guards/{guard.Id}", new
        {
            fullName = guard.FullName,
            mobile = guard.Mobile,
            lotId = otherLot.Id,
            rowVersion = guard.RowVersion,
        })).EnsureSuccessStatusCode();
        var lot = world.Lot;

        var response = await world.Admin.DeleteAsync($"/api/v1/lots/{lot.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/lots/{lot.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await world.Admin.PutAsJsonAsync($"/api/v1/lots/{lot.Id}/status", new { isActive = true, rowVersion = lot.RowVersion }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        var lots = await ApiAssert.OkAsync<List<LotResponse>>(await world.Admin.GetAsync("/api/v1/lots?includeInactive=true"));
        Assert.DoesNotContain(lots, l => l.Id == lot.Id);
        var placeThere = await world.Admin.PostAsJsonAsync("/api/v1/vehicles", new
        {
            registrationNumber = MasterDataHelpers.UniqueRegistration(),
            vehicleTypeId = world.Type.Id,
            brand = "B",
            model = "M",
            colour = "C",
            lotId = lot.Id,
        });
        Assert.Contains("lotId", (await ApiAssert.ErrorAsync(placeThere, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed)).Errors!.Keys);

        var reused = await ApiAssert.OkAsync<LotResponse>(await world.Admin.PostAsJsonAsync("/api/v1/lots", MasterDataHelpers.LotBody(code: lot.Code)));
        Assert.Equal(lot.Code, reused.Code);

        var detail = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal((lot.Id, lot.Name), (detail.OriginLot.Id, detail.OriginLot.Name));
    }

    // ----- Types -----

    [Fact]
    public async Task A_type_with_vehicles_cannot_be_deleted_until_they_are_gone_and_old_trips_keep_its_name()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        (await world.EndAsync(trip.Id)).EnsureSuccessStatusCode();

        var refused = await world.Admin.DeleteAsync($"/api/v1/vehicle-types/{world.Type.Id}");
        (await world.Admin.DeleteAsync($"/api/v1/vehicles/{world.Vehicle.Id}")).EnsureSuccessStatusCode();
        var deleted = await world.Admin.DeleteAsync($"/api/v1/vehicle-types/{world.Type.Id}");

        var body = await ApiAssert.ErrorAsync(refused, HttpStatusCode.Conflict, ErrorCodes.TypeInUse);
        Assert.Contains($"{world.Type.Name} still has 1 vehicle.", body.Detail);
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        var detail = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal(world.Type.Name, detail.Vehicle.Type);
    }

    [Fact]
    public async Task A_deleted_type_leaves_pickers_and_lots_its_name_is_reusable_and_its_category_stays()
    {
        var admin = await factory.AdminClientAsync();
        var (category, type) = await admin.CreateTypeAsync();
        var other = await ApiAssert.OkAsync<TypeResponse>(
            await admin.PostAsJsonAsync($"/api/v1/vehicle-categories/{category.Id}/types", new { name = "Other" }));
        var lot = await admin.CreateLotAsync(typeCapacities:
        [
            new { vehicleTypeId = type.Id, capacity = 4, baselineOccupied = 0 },
            new { vehicleTypeId = other.Id, capacity = 2, baselineOccupied = 0 },
        ]);

        var response = await admin.DeleteAsync($"/api/v1/vehicle-types/{type.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        var categories = await ApiAssert.OkAsync<List<CategoryResponse>>(await admin.GetAsync("/api/v1/vehicle-categories?includeInactive=true"));
        Assert.Equal([other.Id], categories.Single(c => c.Id == category.Id).Types.Select(t => t.Id));
        var renamed = await ApiAssert.OkAsync<CategoryResponse>(
            await admin.PutAsJsonAsync($"/api/v1/vehicle-categories/{category.Id}", new { name = category.Name, isActive = true }));
        Assert.Equal([other.Id], renamed.Types.Select(t => t.Id));
        var afterLot = await ApiAssert.OkAsync<LotResponse>(await admin.GetAsync($"/api/v1/lots/{lot.Id}"));
        Assert.Equal([other.Id], afterLot.ByType.Select(t => t.VehicleTypeId));

        await ApiAssert.ErrorAsync(await admin.DeleteAsync($"/api/v1/vehicle-types/{type.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await admin.PutAsJsonAsync($"/api/v1/vehicle-types/{type.Id}", new { name = type.Name, isActive = true }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        var newVehicle = await admin.PostAsJsonAsync("/api/v1/vehicles", new
        {
            registrationNumber = MasterDataHelpers.UniqueRegistration(),
            vehicleTypeId = type.Id,
            brand = "B",
            model = "M",
            colour = "C",
        });
        Assert.Contains("vehicleTypeId", (await ApiAssert.ErrorAsync(newVehicle, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed)).Errors!.Keys);
        var newLot = await admin.PostAsJsonAsync("/api/v1/lots", MasterDataHelpers.LotBody(
            typeCapacities: [new { vehicleTypeId = type.Id, capacity = 1, baselineOccupied = 0 }]));
        Assert.Contains("typeCapacities", (await ApiAssert.ErrorAsync(newLot, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed)).Errors!.Keys);

        var reused = await ApiAssert.OkAsync<TypeResponse>(
            await admin.PostAsJsonAsync($"/api/v1/vehicle-categories/{category.Id}/types", new { name = type.Name }));
        Assert.NotEqual(type.Id, reused.Id);
        var actions = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "VehicleType" && a.EntityId == type.Id)
            .Select(a => a.Action)
            .ToListAsync());
        Assert.Contains("Delete", actions);
    }

    // ----- Categories -----

    [Fact]
    public async Task A_category_with_vehicles_cannot_be_deleted_until_they_are_gone()
    {
        var admin = await factory.AdminClientAsync();
        var (category, type) = await admin.CreateTypeAsync();
        var vehicle = await admin.CreateVehicleAsync(type.Id, null);

        var refused = await admin.DeleteAsync($"/api/v1/vehicle-categories/{category.Id}");
        (await admin.DeleteAsync($"/api/v1/vehicles/{vehicle.Id}")).EnsureSuccessStatusCode();
        var deleted = await admin.DeleteAsync($"/api/v1/vehicle-categories/{category.Id}");

        var body = await ApiAssert.ErrorAsync(refused, HttpStatusCode.Conflict, ErrorCodes.CategoryInUse);
        Assert.Contains("1 vehicle.", body.Detail);
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
    }

    [Fact]
    public async Task A_deleted_category_and_its_types_leave_pickers_and_lots_and_its_name_is_reusable()
    {
        var admin = await factory.AdminClientAsync();
        var (category, type) = await admin.CreateTypeAsync();
        var lot = await admin.CreateLotAsync(typeCapacities: [new { vehicleTypeId = type.Id, capacity = 4, baselineOccupied = 0 }]);

        var response = await admin.DeleteAsync($"/api/v1/vehicle-categories/{category.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        var categories = await ApiAssert.OkAsync<List<CategoryResponse>>(await admin.GetAsync("/api/v1/vehicle-categories?includeInactive=true"));
        Assert.DoesNotContain(categories, c => c.Id == category.Id);
        var afterLot = await ApiAssert.OkAsync<LotResponse>(await admin.GetAsync($"/api/v1/lots/{lot.Id}"));
        Assert.DoesNotContain(afterLot.ByType, t => t.VehicleTypeId == type.Id);
        await ApiAssert.ErrorAsync(
            await admin.PutAsJsonAsync($"/api/v1/vehicle-categories/{category.Id}", new { name = category.Name, isActive = true }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await admin.PutAsJsonAsync($"/api/v1/vehicle-types/{type.Id}", new { name = type.Name, isActive = true }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        var newVehicle = await admin.PostAsJsonAsync("/api/v1/vehicles", new
        {
            registrationNumber = MasterDataHelpers.UniqueRegistration(),
            vehicleTypeId = type.Id,
            brand = "B",
            model = "M",
            colour = "C",
        });
        Assert.Contains("vehicleTypeId", (await ApiAssert.ErrorAsync(newVehicle, HttpStatusCode.BadRequest, ErrorCodes.ValidationFailed)).Errors!.Keys);

        var reused = await ApiAssert.OkAsync<CategoryResponse>(await admin.PostAsJsonAsync("/api/v1/vehicle-categories", new { name = category.Name }));
        Assert.NotEqual(category.Id, reused.Id);
        var actions = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "VehicleCategory" && a.EntityId == category.Id)
            .Select(a => a.Action)
            .ToListAsync());
        Assert.Contains("Delete", actions);
    }

    // ----- Guards -----

    [Fact]
    public async Task A_deleted_guard_is_signed_out_cannot_sign_in_leaves_lists_and_lot_and_trips_keep_the_name()
    {
        var world = await TripWorld.CreateAsync(factory);
        var trip = await world.StartedTripAsync();
        (await world.Guard.PutAsJsonAsync("/api/v1/devices/push-token", new { token = $"fcm-{Guid.NewGuid():N}" })).EnsureSuccessStatusCode();
        var guard = world.GuardUser;

        var response = await world.Admin.DeleteAsync($"/api/v1/guards/{guard.Id}");

        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await world.Guard.GetAsync("/api/v1/auth/me")).StatusCode);
        await ApiAssert.ErrorAsync(
            await factory.CreateApiClient().LoginAsync(guard.LoginId, ApiFactory.DefaultPassword),
            HttpStatusCode.Unauthorized,
            ErrorCodes.InvalidCredentials);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/guards/{guard.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(await world.Admin.GetAsync($"/api/v1/guards/{guard.Id}/profile"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await world.Admin.PostAsJsonAsync($"/api/v1/guards/{guard.Id}/reset-password", new { newPassword = "Reset-Pass-123" }),
            HttpStatusCode.NotFound,
            ErrorCodes.NotFound);
        var listed = await ApiAssert.OkAsync<PagedResult<GuardResponse>>(await world.Admin.GetAsync($"/api/v1/guards?search={guard.LoginId}"));
        Assert.Empty(listed.Items);

        var (lotId, phones) = await factory.WithDbAsync(async (db, _) => (
            await db.Users.Where(u => u.Id == guard.Id).Select(u => u.LotId).SingleAsync(),
            await db.DeviceTokens.CountAsync(t => t.UserId == guard.Id)));
        Assert.Null(lotId);
        Assert.Equal(0, phones);

        var detail = await ApiAssert.OkAsync<TripDetailResponse>(await world.Admin.GetAsync($"/api/v1/trips/{trip.Id}"));
        Assert.Equal(guard.FullName, detail.StartedBy.FullName);
        var audit = await factory.WithDbAsync((db, _) => db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "User" && a.EntityId == guard.Id)
            .OrderByDescending(a => a.Id)
            .FirstAsync());
        Assert.Equal("Delete", audit.Action);
    }

    // ----- Admins -----

    [Fact]
    public async Task An_admin_can_delete_another_admin_but_not_themselves()
    {
        var admin = await factory.AdminClientAsync();
        var me = await ApiAssert.OkAsync<MeResponse>(await admin.GetAsync("/api/v1/auth/me"));
        var other = await ApiAssert.OkAsync<AdminResponse>(await admin.PostAsJsonAsync("/api/v1/admins", new
        {
            fullName = MasterDataHelpers.Unique("Admin"),
            mobile = "+971500000041",
            password = "Other-Admin-1",
        }));

        var self = await admin.DeleteAsync($"/api/v1/admins/{me.Id}");
        var deleted = await admin.DeleteAsync($"/api/v1/admins/{other.Id}");

        await ApiAssert.ErrorAsync(self, HttpStatusCode.Conflict, ErrorCodes.CannotDeleteSelf);
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        var admins = await ApiAssert.OkAsync<List<AdminResponse>>(await admin.GetAsync("/api/v1/admins"));
        Assert.Contains(admins, a => a.Id == me.Id);
        Assert.DoesNotContain(admins, a => a.Id == other.Id);
        await ApiAssert.ErrorAsync(await admin.GetAsync($"/api/v1/admins/{other.Id}"), HttpStatusCode.NotFound, ErrorCodes.NotFound);
        await ApiAssert.ErrorAsync(
            await factory.CreateApiClient().LoginAsync(other.LoginId, "Other-Admin-1"),
            HttpStatusCode.Unauthorized,
            ErrorCodes.InvalidCredentials);
    }
}

/// <summary>The last active admin can't be deleted (D-082); on its own database, so no other test's admins count.</summary>
public sealed class LastAdminTests(ApiFactory factory) : IClassFixture<ApiFactory>
{
    [Fact]
    public async Task Two_admins_deleting_each_other_at_once_leave_one_active_admin()
    {
        var first = await factory.AdminClientAsync();
        var firstMe = await ApiAssert.OkAsync<MeResponse>(await first.GetAsync("/api/v1/auth/me"));
        var second = await ApiAssert.OkAsync<AdminResponse>(await first.PostAsJsonAsync("/api/v1/admins", new
        {
            fullName = MasterDataHelpers.Unique("Admin"),
            mobile = "+971500000042",
            password = "Second-Admin-1",
        }));
        var secondClient = factory.CreateApiClient();
        (await secondClient.LoginAsync(second.LoginId, "Second-Admin-1")).EnsureSuccessStatusCode();

        var responses = await Task.WhenAll(
            first.DeleteAsync($"/api/v1/admins/{second.Id}"),
            secondClient.DeleteAsync($"/api/v1/admins/{firstMe.Id}"));

        Assert.Single(responses, r => r.StatusCode == HttpStatusCode.NoContent);
        var loser = Assert.Single(responses, r => r.StatusCode != HttpStatusCode.NoContent);
        Assert.True(
            loser.StatusCode is HttpStatusCode.Conflict or HttpStatusCode.Unauthorized,
            $"Expected 409 LAST_ADMIN, or 401 if the loser's session had already ended; got {(int)loser.StatusCode}.");
        if (loser.StatusCode == HttpStatusCode.Conflict)
        {
            await ApiAssert.ErrorAsync(loser, HttpStatusCode.Conflict, ErrorCodes.LastAdmin);
        }

        var activeAdmins = await factory.WithDbAsync((db, _) =>
            db.Users.CountAsync(u => u.Role == UserRole.Admin && u.IsActive && u.DeletedAtUtc == null));
        Assert.Equal(1, activeAdmins);
    }
}
