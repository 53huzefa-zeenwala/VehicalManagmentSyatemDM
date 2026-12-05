using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Features.Trips;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>
/// Drivers' emergency requests (D-064): admins list them and act (cancel the trip, change the driver) or dismiss them.
/// Every action returns the trip as it now is.
/// </summary>
[ApiController]
[Route("api/v1/trip-requests")]
[Authorize(Roles = Roles.Admin)]
public sealed class TripRequestsController(TripService trips, TripQueries queries) : ControllerBase
{
    /// <summary>Requests, newest first; filter by status (Open for the ones waiting).</summary>
    [HttpGet]
    public Task<PagedResult<TripRequestResponse>> List([FromQuery] TripRequestQuery query, CancellationToken cancellationToken) =>
        queries.RequestsAsync(query, cancellationToken);

    [HttpPost("{id:int}/cancel-trip")]
    public Task<TripDetailResponse> CancelTrip(int id, CancelTripRequest request, CancellationToken cancellationToken) =>
        trips.CancelByRequestAsync(User.GetUserId(), id, request, cancellationToken);

    [HttpPost("{id:int}/change-driver")]
    public Task<TripDetailResponse> ChangeDriver(int id, ChangeTripDriverRequest request, CancellationToken cancellationToken) =>
        trips.ChangeDriverByRequestAsync(User.GetUserId(), id, request, cancellationToken);

    [HttpPost("{id:int}/dismiss")]
    public Task<TripDetailResponse> Dismiss(int id, DismissTripRequest request, CancellationToken cancellationToken) =>
        trips.DismissRequestAsync(User.GetUserId(), id, request, cancellationToken);
}
