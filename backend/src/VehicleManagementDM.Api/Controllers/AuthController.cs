using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Features.Accounts;
using VehicleManagementDM.Api.Features.Auth;
using VehicleManagementDM.Api.Features.Auth.Dtos;

namespace VehicleManagementDM.Api.Controllers;

[ApiController]
[Route("api/v1/auth")]
public sealed class AuthController(AuthService authService, ProfileService profiles, AccountService accounts) : ControllerBase
{
    /// <summary>Signs in with ID and password and sets the session cookie (AUTH-01).</summary>
    [HttpPost("login")]
    [AllowAnonymous]
    [EnableRateLimiting(AuthConstants.LoginRateLimitPolicy)]
    public Task<MeResponse> Login(LoginRequest request, CancellationToken cancellationToken) =>
        authService.LoginAsync(request, cancellationToken);

    /// <summary>Ends the session and clears the cookie.</summary>
    [HttpPost("logout")]
    public async Task<IActionResult> Logout()
    {
        await authService.LogoutAsync();
        return NoContent();
    }

    /// <summary>The signed-in user.</summary>
    [HttpGet("me")]
    public Task<MeResponse> Me(CancellationToken cancellationToken) =>
        authService.GetMeAsync(User.GetUserId(), cancellationToken);

    /// <summary>The signed-in user's profile: app version, activity this month and all time, latest trips and transfers.</summary>
    [HttpGet("me/profile")]
    public Task<ProfileResponse> Profile(CancellationToken cancellationToken) =>
        profiles.GetOwnAsync(User.GetUserId(), cancellationToken);

    /// <summary>
    /// Sets the caller's own photo from their profile, staff or admin (D-068): multipart form field "file", JPEG or
    /// PNG, up to 20 MB.
    /// </summary>
    [HttpPut("me/photo")]
    [RequestSizeLimit(VehiclesController.PhotoRequestLimit)]
    [RequestFormLimits(MultipartBodyLengthLimit = VehiclesController.PhotoRequestLimit)]
    public async Task<MeResponse> SetPhoto(IFormFile? file, CancellationToken cancellationToken)
    {
        if (file is null || file.Length == 0)
        {
            throw BadRequestException.ForField("file", "Choose a photo to upload.");
        }

        await using (var content = file.OpenReadStream())
        {
            await accounts.SetOwnPhotoAsync(User.GetUserId(), content, cancellationToken);
        }

        return await authService.GetMeAsync(User.GetUserId(), cancellationToken);
    }

    /// <summary>Removes the caller's own photo (D-068).</summary>
    [HttpDelete("me/photo")]
    public async Task<MeResponse> RemovePhoto(CancellationToken cancellationToken)
    {
        await accounts.RemoveOwnPhotoAsync(User.GetUserId(), cancellationToken);
        return await authService.GetMeAsync(User.GetUserId(), cancellationToken);
    }

    /// <summary>Changes the caller's own password; other sessions end (P-14, AUTH-07).</summary>
    [HttpPost("change-password")]
    public async Task<IActionResult> ChangePassword(ChangePasswordRequest request, CancellationToken cancellationToken)
    {
        await authService.ChangePasswordAsync(User.GetUserId(), request, cancellationToken);
        return NoContent();
    }
}
