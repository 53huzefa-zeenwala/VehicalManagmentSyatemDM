using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Features.Trips;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>
/// Trips (TRP). Staff start, swap and end their own trips and send emergency requests; admins end forgotten trips
/// (D-063) and answer requests (D-064, <see cref="TripRequestsController"/>).
/// </summary>
[ApiController]
[Route("api/v1/trips")]
public sealed class TripsController(TripService trips, TripQueries queries) : ControllerBase
{
    /// <summary>Scanned QR code or typed registration → vehicle card and whether it can be started (QR-05, QR-06).</summary>
    [HttpGet("/api/v1/vehicles/lookup")]
    [Authorize(Roles = Roles.Staff)]
    public Task<VehicleLookupResponse> Lookup([FromQuery] VehicleLookupQuery query, CancellationToken cancellationToken) =>
        trips.LookupAsync(User.GetUserId(), query, cancellationToken);

    /// <summary>Starts a trip (TRP-01..03).</summary>
    [HttpPost]
    [Authorize(Roles = Roles.Staff)]
    public async Task<ActionResult<TripDetailResponse>> Start(StartTripRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await trips.StartAsync(User.GetUserId(), request, cancellationToken));

    /// <summary>The caller's running trip, or 204 when there is none (TRP-04).</summary>
    [HttpGet("active")]
    [Authorize(Roles = Roles.Staff)]
    public async Task<ActionResult<TripDetailResponse>> Active(CancellationToken cancellationToken)
    {
        var trip = await queries.GetActiveForStaffAsync(User.GetUserId(), cancellationToken);
        return trip is null ? NoContent() : Ok(trip);
    }

    /// <summary>Trip history (TRP-12): staff get trips they took part in; admins get all, with filters.</summary>
    [HttpGet]
    public Task<PagedResult<TripSummaryResponse>> List([FromQuery] TripQuery query, CancellationToken cancellationToken) =>
        queries.ListAsync(query, User.GetUserId(), User.IsInRole(Roles.Admin), cancellationToken);

    /// <summary>Active trips, overdue first, for the admin Live tab (TRP-05).</summary>
    [HttpGet("live")]
    [Authorize(Roles = Roles.Admin)]
    public Task<IReadOnlyList<TripSummaryResponse>> Live([FromQuery] LiveTripsQuery query, CancellationToken cancellationToken) =>
        queries.LiveAsync(query, cancellationToken);

    /// <summary>Trip detail with segments (TRP-10). Staff only see trips they took part in.</summary>
    [HttpGet("{id:int}")]
    public Task<TripDetailResponse> Get(int id, CancellationToken cancellationToken) =>
        queries.GetDetailAsync(id, User.GetUserId(), User.IsInRole(Roles.Admin), null, cancellationToken);

    [HttpPost("{id:int}/swap-vehicle")]
    [Authorize(Roles = Roles.Staff)]
    public Task<TripDetailResponse> SwapVehicle(int id, SwapVehicleRequest request, CancellationToken cancellationToken) =>
        trips.SwapVehicleAsync(User.GetUserId(), id, request, cancellationToken);

    /// <summary>
    /// Retired (D-064): drivers send an emergency request instead. Kept so older apps get a clear answer, not "not found".
    /// </summary>
    [HttpPost("{id:int}/handover")]
    [HttpPost("{id:int}/cancel")]
    [Authorize(Roles = Roles.Staff)]
    [ApiExplorerSettings(IgnoreApi = true)]
    public IActionResult Retired(int id) => throw new ConflictException(
        ErrorCodes.EmergencyRequestRequired,
        "Ask an admin",
        "Drivers can no longer cancel or hand over a trip themselves. Update the app and send an emergency request.");

    /// <summary>Retired with hand-over (D-064): older apps load this before handing over, so they get the clear answer too.</summary>
    [HttpGet("~/api/v1/staff/handover-candidates")]
    [Authorize(Roles = Roles.Staff)]
    [ApiExplorerSettings(IgnoreApi = true)]
    public IActionResult RetiredHandoverCandidates() => Retired(0);

    /// <summary>The driver's emergency request: cancel the ride or change the driver (D-064).</summary>
    [HttpPost("{id:int}/requests")]
    [Authorize(Roles = Roles.Staff)]
    public async Task<ActionResult<TripDetailResponse>> SendRequest(int id, SendTripRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await trips.SendRequestAsync(User.GetUserId(), id, request, cancellationToken));

    /// <summary>Ends the trip; the response is the trip summary, with lot-capacity warnings if any (TRP-09, TRP-10).</summary>
    [HttpPost("{id:int}/end")]
    [Authorize(Roles = Roles.Staff)]
    public Task<TripDetailResponse> End(int id, EndTripRequest request, CancellationToken cancellationToken) =>
        trips.EndAsync(User.GetUserId(), id, request, cancellationToken);

    /// <summary>An admin ends a trip the driver forgot (D-063).</summary>
    [HttpPost("{id:int}/admin-end")]
    [Authorize(Roles = Roles.Admin)]
    public Task<TripDetailResponse> AdminEnd(int id, AdminEndTripRequest request, CancellationToken cancellationToken) =>
        trips.AdminEndAsync(User.GetUserId(), id, request, cancellationToken);

    /// <summary>A staff member's trips and hours in a period (STF-03).</summary>
    [HttpGet("/api/v1/staff/{staffId:int}/trips")]
    [Authorize(Roles = Roles.Admin)]
    public Task<StaffTripsResponse> StaffTrips(int staffId, [FromQuery] HoursQuery query, CancellationToken cancellationToken) =>
        queries.StaffTripsAsync(staffId, query, cancellationToken);
}
