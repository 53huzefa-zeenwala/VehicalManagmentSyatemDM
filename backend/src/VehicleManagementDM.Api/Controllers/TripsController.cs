using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Features.Trips;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>
/// Trips (TRP, D-072). Guards scan vehicles Out (start, with their signature) and In (end) at their lot; admins see
/// every trip and end ones that were never scanned In (D-063).
/// </summary>
[ApiController]
[Route("api/v1/trips")]
public sealed class TripsController(TripService trips, TripQueries queries) : ControllerBase
{
    /// <summary>Scanned QR code or typed registration → vehicle card, Out or In, and whether the guard can go on (QR-05, QR-06).</summary>
    [HttpGet("/api/v1/vehicles/lookup")]
    [Authorize(Roles = Roles.Guard)]
    public Task<VehicleLookupResponse> Lookup([FromQuery] VehicleLookupQuery query, CancellationToken cancellationToken) =>
        trips.LookupAsync(User.GetUserId(), query, cancellationToken);

    /// <summary>Out: starts a trip at the guard's lot.</summary>
    [HttpPost]
    [Authorize(Roles = Roles.Guard)]
    public async Task<ActionResult<TripDetailResponse>> Start(StartTripRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await trips.StartAsync(User.GetUserId(), request, cancellationToken));

    /// <summary>In: ends an open trip; the vehicle is returned to the guard's lot, with lot-capacity warnings if any.</summary>
    [HttpPost("{id:int}/end")]
    [Authorize(Roles = Roles.Guard)]
    public Task<TripDetailResponse> End(int id, CancellationToken cancellationToken) =>
        trips.EndAsync(User.GetUserId(), id, cancellationToken);

    /// <summary>The guard's trips: open ones they started, and those that ended today (G-05).</summary>
    [HttpGet("mine")]
    [Authorize(Roles = Roles.Guard)]
    public Task<GuardTripsResponse> Mine(CancellationToken cancellationToken) =>
        queries.GuardTripsAsync(User.GetUserId(), cancellationToken);

    /// <summary>Trip history with filters (TRP-12).</summary>
    [HttpGet]
    [Authorize(Roles = Roles.Admin)]
    public Task<PagedResult<TripSummaryResponse>> List([FromQuery] TripQuery query, CancellationToken cancellationToken) =>
        queries.ListAsync(query, cancellationToken);

    /// <summary>Open trips, overdue first, for the admin Live tab (TRP-05).</summary>
    [HttpGet("live")]
    [Authorize(Roles = Roles.Admin)]
    public Task<IReadOnlyList<TripSummaryResponse>> Live([FromQuery] LiveTripsQuery query, CancellationToken cancellationToken) =>
        queries.LiveAsync(query, cancellationToken);

    /// <summary>Trip detail (TRP-10). Guards only see trips they started or ended.</summary>
    [HttpGet("{id:int}")]
    public Task<TripDetailResponse> Get(int id, CancellationToken cancellationToken) =>
        queries.GetDetailAsync(id, User.GetUserId(), User.IsInRole(Roles.Admin), null, cancellationToken);

    /// <summary>An admin ends a trip that was never scanned In (D-063).</summary>
    [HttpPost("{id:int}/admin-end")]
    [Authorize(Roles = Roles.Admin)]
    public Task<TripDetailResponse> AdminEnd(int id, AdminEndTripRequest request, CancellationToken cancellationToken) =>
        trips.AdminEndAsync(User.GetUserId(), id, request, cancellationToken);
}
