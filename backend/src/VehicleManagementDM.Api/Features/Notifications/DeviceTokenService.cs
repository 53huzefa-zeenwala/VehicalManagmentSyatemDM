using System.ComponentModel.DataAnnotations;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Data.Configurations;
using VehicleManagementDM.Api.Domain.Entities;

namespace VehicleManagementDM.Api.Features.Notifications;

/// <summary>A phone's Firebase registration token (D-061).</summary>
public sealed class PushTokenRequest
{
    [Required(ErrorMessage = "Send the phone's push token.")]
    [StringLength(DeviceTokenConfiguration.TokenMaxLength, MinimumLength = 20, ErrorMessage = "This isn't a valid push token.")]
    public string Token { get; set; } = string.Empty;
}

/// <summary>Which phones get a person's push notifications (D-061).</summary>
public sealed class DeviceTokenService(AppDbContext db, TimeProvider timeProvider)
{
    /// <summary>
    /// Links the token to the signed-in person. A token another person registered on the same phone moves to this
    /// person, so they stop getting that person's notifications.
    /// </summary>
    public async Task RegisterAsync(int userId, string token, CancellationToken cancellationToken)
    {
        token = token.Trim();
        var now = timeProvider.GetUtcNow().UtcDateTime;
        var updated = await db.DeviceTokens.Where(t => t.Token == token)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.UserId, userId).SetProperty(t => t.LastSeenAtUtc, now), cancellationToken);
        if (updated > 0)
        {
            return;
        }

        db.DeviceTokens.Add(new DeviceToken { UserId = userId, Token = token, CreatedAtUtc = now, LastSeenAtUtc = now });
        try
        {
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            // The same phone registered twice at once (sign-in and token refresh): the other call stored it first.
            db.ChangeTracker.Clear();
            var moved = await db.DeviceTokens.Where(t => t.Token == token)
                .ExecuteUpdateAsync(s => s.SetProperty(t => t.UserId, userId).SetProperty(t => t.LastSeenAtUtc, now), cancellationToken);
            if (moved == 0)
            {
                throw;
            }
        }
    }

    /// <summary>Stops pushes to this phone for the signed-in person (sign-out). Unknown tokens are ignored.</summary>
    public Task RemoveAsync(int userId, string token, CancellationToken cancellationToken)
    {
        token = token.Trim();
        return db.DeviceTokens.Where(t => t.UserId == userId && t.Token == token).ExecuteDeleteAsync(cancellationToken);
    }
}
