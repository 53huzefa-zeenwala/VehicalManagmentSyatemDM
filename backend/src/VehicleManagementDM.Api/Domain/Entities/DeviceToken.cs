namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>
/// A phone that receives push notifications for a person (D-061): its Firebase Cloud Messaging registration token.
/// Registered after sign-in, removed at sign-out or when Firebase reports the token as no longer valid. A person can
/// have several phones; a token belongs to one person (signing in as someone else on the same phone moves it).
/// </summary>
public class DeviceToken
{
    public int Id { get; set; }

    public int UserId { get; set; }

    public string Token { get; set; } = string.Empty;

    public DateTime CreatedAtUtc { get; set; }

    /// <summary>Last time the app registered it (each sign-in and app start while signed in).</summary>
    public DateTime LastSeenAtUtc { get; set; }

    public User? User { get; set; }
}
