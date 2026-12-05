using Microsoft.AspNetCore.Mvc;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Features.Notifications;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>The signed-in person's phones for push notifications (D-061). Any role.</summary>
[ApiController]
[Route("api/v1/devices")]
public sealed class DevicesController(DeviceTokenService tokens) : ControllerBase
{
    /// <summary>Registers this phone (after sign-in and whenever Firebase gives the app a new token).</summary>
    [HttpPut("push-token")]
    public async Task<IActionResult> Register(PushTokenRequest request, CancellationToken cancellationToken)
    {
        await tokens.RegisterAsync(User.GetUserId(), request.Token, cancellationToken);
        return NoContent();
    }

    /// <summary>Unregisters this phone (before sign-out). Allowed for outdated apps too (D-058), like sign-out.</summary>
    [HttpDelete("push-token")]
    public async Task<IActionResult> Remove(PushTokenRequest request, CancellationToken cancellationToken)
    {
        await tokens.RemoveAsync(User.GetUserId(), request.Token, cancellationToken);
        return NoContent();
    }
}
