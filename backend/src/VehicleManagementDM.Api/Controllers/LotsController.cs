using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Features.Lots;
using VehicleManagementDM.Api.Features.Lots.Dtos;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>Parking lots (LOT-01..07). Everyone signed in sees lots and availability; admins manage them.</summary>
[ApiController]
[Route("api/v1/lots")]
public sealed class LotsController(LotService lots) : ControllerBase
{
    /// <summary>All lots with occupancy, for the list (no map in v1, D-056). Guards see active lots only.</summary>
    [HttpGet]
    public Task<IReadOnlyList<LotResponse>> List([FromQuery] bool includeInactive, CancellationToken cancellationToken) =>
        lots.ListAsync(includeInactive && User.IsInRole(Roles.Admin), cancellationToken);

    [HttpGet("{id:int}")]
    public Task<LotResponse> Get(int id, CancellationToken cancellationToken) =>
        lots.GetAsync(id, includeInactive: User.IsInRole(Roles.Admin), cancellationToken);

    /// <summary>Vehicles parked at the lot now, by registration (lot detail, D-077). Guards: their own lot only.</summary>
    [HttpGet("{id:int}/vehicles")]
    public Task<IReadOnlyList<LotVehicleResponse>> Vehicles(int id, CancellationToken cancellationToken) =>
        lots.VehiclesAsync(id, User.GetUserId(), User.IsInRole(Roles.Admin), cancellationToken);

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<LotResponse>> Create(LotRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await lots.CreateAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public Task<LotResponse> Update(int id, UpdateLotRequest request, CancellationToken cancellationToken) =>
        lots.UpdateAsync(id, request, cancellationToken);

    [HttpPut("{id:int}/status")]
    [Authorize(Roles = Roles.Admin)]
    public Task<LotResponse> SetStatus(int id, LotStatusRequest request, CancellationToken cancellationToken) =>
        lots.SetStatusAsync(id, request, cancellationToken);

    /// <summary>Deletes the lot (D-082): hidden everywhere, kept in trip history. Not while vehicles or guards are there.</summary>
    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await lots.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
