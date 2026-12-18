using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Accounts;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>Guard management for admins (STF-01..02, D-072). Each guard works at one lot.</summary>
[ApiController]
[Route("api/v1/guards")]
[Authorize(Roles = Roles.Admin)]
public sealed class GuardsController(AccountService accounts, ProfileService profiles) : ControllerBase
{
    [HttpGet]
    public Task<PagedResult<GuardResponse>> List([FromQuery] GuardQuery query, CancellationToken cancellationToken) =>
        accounts.ListGuardsAsync(query, cancellationToken);

    [HttpGet("{id:int}")]
    public Task<GuardResponse> Get(int id, CancellationToken cancellationToken) =>
        accounts.GetGuardAsync(id, cancellationToken);

    /// <summary>The guard's profile: lot, last seen, app version, lock-out, activity, latest trips.</summary>
    [HttpGet("{id:int}/profile")]
    public Task<ProfileResponse> Profile(int id, CancellationToken cancellationToken) =>
        profiles.GetAsync(id, UserRole.Guard, User.GetUserId(), cancellationToken);

    /// <summary>Creates a guard account; the response carries the generated Guard ID (AUTH-03).</summary>
    [HttpPost]
    public async Task<ActionResult<GuardResponse>> Create(CreateGuardRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await accounts.CreateGuardAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    public Task<GuardResponse> Update(int id, UpdateGuardRequest request, CancellationToken cancellationToken) =>
        accounts.UpdateGuardAsync(id, request, cancellationToken);

    [HttpPut("{id:int}/status")]
    public async Task<GuardResponse> SetStatus(int id, AccountStatusRequest request, CancellationToken cancellationToken)
    {
        await accounts.SetStatusAsync(id, UserRole.Guard, request, User.GetUserId(), cancellationToken);
        return await accounts.GetGuardAsync(id, cancellationToken);
    }

    /// <summary>Deletes a guard (D-082): signed out, can't sign in, leaves their lot; their trips keep their name.</summary>
    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await accounts.DeleteAsync(id, UserRole.Guard, User.GetUserId(), cancellationToken);
        return NoContent();
    }

    [HttpPost("{id:int}/reset-password")]
    public async Task<IActionResult> ResetPassword(int id, ResetPasswordRequest request, CancellationToken cancellationToken)
    {
        await accounts.ResetPasswordAsync(id, UserRole.Guard, request.NewPassword, cancellationToken);
        return NoContent();
    }

    /// <summary>Uploads the guard's photo as multipart form field "file" (JPEG or PNG, up to 20 MB).</summary>
    [HttpPut("{id:int}/photo")]
    [RequestSizeLimit(VehiclesController.PhotoRequestLimit)]
    [RequestFormLimits(MultipartBodyLengthLimit = VehiclesController.PhotoRequestLimit)]
    public async Task<GuardResponse> SetPhoto(int id, IFormFile? file, CancellationToken cancellationToken)
    {
        if (file is null || file.Length == 0)
        {
            throw BadRequestException.ForField("file", "Choose a photo to upload.");
        }

        await using var content = file.OpenReadStream();
        return await accounts.SetGuardPhotoAsync(id, content, cancellationToken);
    }

    /// <summary>Removes the guard's photo (D-068).</summary>
    [HttpDelete("{id:int}/photo")]
    public Task<GuardResponse> RemovePhoto(int id, CancellationToken cancellationToken) =>
        accounts.RemoveGuardPhotoAsync(id, cancellationToken);
}
