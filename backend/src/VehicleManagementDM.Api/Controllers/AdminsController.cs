using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Accounts;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>Admin accounts (AUTH-05, AUTH-06). Every admin has full access.</summary>
[ApiController]
[Route("api/v1/admins")]
[Authorize(Roles = Roles.Admin)]
public sealed class AdminsController(AccountService accounts, ProfileService profiles) : ControllerBase
{
    [HttpGet]
    public Task<IReadOnlyList<AdminResponse>> List(CancellationToken cancellationToken) =>
        accounts.ListAdminsAsync(cancellationToken);

    [HttpGet("{id:int}")]
    public Task<AdminResponse> Get(int id, CancellationToken cancellationToken) =>
        accounts.GetAdminAsync(id, cancellationToken);

    /// <summary>The admin's profile: last seen, app version, lock-out, activity, latest trips they ended.</summary>
    [HttpGet("{id:int}/profile")]
    public Task<ProfileResponse> Profile(int id, CancellationToken cancellationToken) =>
        profiles.GetAsync(id, UserRole.Admin, User.GetUserId(), cancellationToken);

    /// <summary>Creates an admin account; the response carries the generated Admin ID (D-037).</summary>
    [HttpPost]
    public async Task<ActionResult<AdminResponse>> Create(CreateAdminRequest request, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await accounts.CreateAdminAsync(request, cancellationToken));

    [HttpPut("{id:int}")]
    public Task<AdminResponse> Update(int id, UpdateAdminRequest request, CancellationToken cancellationToken) =>
        accounts.UpdateAdminAsync(id, request, cancellationToken);

    /// <summary>Deactivates or reactivates an admin; admins can't deactivate themselves.</summary>
    [HttpPut("{id:int}/status")]
    public async Task<AdminResponse> SetStatus(int id, AccountStatusRequest request, CancellationToken cancellationToken)
    {
        await accounts.SetStatusAsync(id, UserRole.Admin, request, User.GetUserId(), cancellationToken);
        return await accounts.GetAdminAsync(id, cancellationToken);
    }

    /// <summary>Deletes an admin (D-082): signed out, can't sign in, kept in history. Not yourself or the last active admin.</summary>
    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await accounts.DeleteAsync(id, UserRole.Admin, User.GetUserId(), cancellationToken);
        return NoContent();
    }

    [HttpPost("{id:int}/reset-password")]
    public async Task<IActionResult> ResetPassword(int id, ResetPasswordRequest request, CancellationToken cancellationToken)
    {
        await accounts.ResetPasswordAsync(id, UserRole.Admin, request.NewPassword, cancellationToken);
        return NoContent();
    }

    /// <summary>Uploads an admin's photo as multipart form field "file" (JPEG or PNG, up to 20 MB).</summary>
    [HttpPut("{id:int}/photo")]
    [RequestSizeLimit(VehiclesController.PhotoRequestLimit)]
    [RequestFormLimits(MultipartBodyLengthLimit = VehiclesController.PhotoRequestLimit)]
    public async Task<AdminResponse> SetPhoto(int id, IFormFile? file, CancellationToken cancellationToken)
    {
        if (file is null || file.Length == 0)
        {
            throw BadRequestException.ForField("file", "Choose a photo to upload.");
        }

        await using var content = file.OpenReadStream();
        return await accounts.SetAdminPhotoAsync(id, content, cancellationToken);
    }

    /// <summary>Removes an admin's photo (D-068).</summary>
    [HttpDelete("{id:int}/photo")]
    public Task<AdminResponse> RemovePhoto(int id, CancellationToken cancellationToken) =>
        accounts.RemoveAdminPhotoAsync(id, cancellationToken);
}
