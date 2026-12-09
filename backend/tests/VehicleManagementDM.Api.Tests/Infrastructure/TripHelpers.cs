using System.Net.Http.Json;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Features.VehicleCategories;
using VehicleManagementDM.Api.Features.Vehicles.Dtos;
using VehicleManagementDM.Api.Tests.Files;

namespace VehicleManagementDM.Api.Tests.Infrastructure;

/// <summary>A small, isolated world for trip tests: a lot, a vehicle type, a vehicle parked there and a signed-in guard of that lot.</summary>
public sealed record TripWorld(
    ApiFactory Factory,
    HttpClient Admin,
    HttpClient Guard,
    GuardResponse GuardUser,
    LotResponse Lot,
    TypeResponse Type,
    VehicleResponse Vehicle)
{
    public static readonly string Signature = Convert.ToBase64String(FileStoreTests.Png);

    public static async Task<TripWorld> CreateAsync(ApiFactory factory, int lotCapacity = 10)
    {
        var admin = await factory.AdminClientAsync();
        var (_, type) = await admin.CreateTypeAsync();
        var lot = await admin.CreateLotAsync(totalCapacity: lotCapacity);
        var vehicle = await admin.CreateVehicleAsync(type.Id, lot.Id);
        var (guardUser, guard) = await NewGuardAsync(factory, admin, lot.Id);
        return new TripWorld(factory, admin, guard, guardUser, lot, type, vehicle);
    }

    public static async Task<(GuardResponse User, HttpClient Client)> NewGuardAsync(ApiFactory factory, HttpClient admin, int lotId)
    {
        var user = await admin.CreateGuardAsync(lotId);
        var client = factory.CreateApiClient();
        (await client.LoginAsync(user.LoginId, ApiFactory.DefaultPassword)).EnsureSuccessStatusCode();
        return (user, client);
    }

    /// <summary>Another guard, at this world's lot or at <paramref name="lotId"/>.</summary>
    public Task<(GuardResponse User, HttpClient Client)> AnotherGuardAsync(int? lotId = null) => NewGuardAsync(Factory, Admin, lotId ?? Lot.Id);

    public Task<VehicleResponse> AnotherVehicleAsync(int? lotId = -1) => Admin.CreateVehicleAsync(Type.Id, lotId == -1 ? Lot.Id : lotId);

    public Task<HttpResponseMessage> LookupAsync(HttpClient? guard = null, VehicleResponse? vehicle = null) =>
        (guard ?? Guard).GetAsync($"/api/v1/vehicles/lookup?qr={(vehicle ?? Vehicle).QrToken}");

    public Task<HttpResponseMessage> StartAsync(HttpClient? guard = null, VehicleResponse? vehicle = null, string? signature = null) =>
        (guard ?? Guard).PostAsJsonAsync("/api/v1/trips", new
        {
            vehicleQrToken = (vehicle ?? Vehicle).QrToken,
            signaturePngBase64 = signature ?? Signature,
        });

    public async Task<TripDetailResponse> StartedTripAsync(HttpClient? guard = null, VehicleResponse? vehicle = null) =>
        await ApiAssert.OkAsync<TripDetailResponse>(await StartAsync(guard, vehicle));

    public Task<HttpResponseMessage> EndAsync(int tripId, HttpClient? guard = null) =>
        (guard ?? Guard).PostAsync($"/api/v1/trips/{tripId}/end", null);

    public async Task<VehicleResponse> AdminVehicleAsync(int id) =>
        await ApiAssert.OkAsync<VehicleResponse>(await Admin.GetAsync($"/api/v1/vehicles/{id}"));
}
