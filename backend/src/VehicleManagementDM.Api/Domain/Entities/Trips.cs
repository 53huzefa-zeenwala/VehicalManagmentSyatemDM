using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>
/// One vehicle's time outside a lot (D-072, D-073): a guard scans it Out at their lot (signing only before D-086); a
/// guard at any lot scans it In, or an admin ends it when it was forgotten (D-063). No driver is recorded. Admin
/// actions are audited.
/// </summary>
public class Trip : IAuditable
{
    public int Id { get; set; }

    public TripStatus Status { get; set; } = TripStatus.Active;

    public int VehicleId { get; set; }

    public Vehicle Vehicle { get; set; } = null!;

    /// <summary>The starting guard's lot.</summary>
    public int OriginLotId { get; set; }

    public ParkingLot OriginLot { get; set; } = null!;

    /// <summary>
    /// The vehicle wasn't recorded at the origin lot when the trip started, so it was moved there first (D-072):
    /// <see cref="MovedFromLotId"/> is where it was recorded, null = "Not at a lot".
    /// </summary>
    public bool MovedToOrigin { get; set; }

    public int? MovedFromLotId { get; set; }

    public ParkingLot? MovedFromLot { get; set; }

    /// <summary>The guard who scanned the vehicle Out.</summary>
    public int StartedByUserId { get; set; }

    public User StartedBy { get; set; } = null!;

    /// <summary>
    /// The starting guard's signature (D-034), when one was sent: only older DM Guard apps sign (D-086). Null for trips
    /// started without one.
    /// </summary>
    public string? SignatureFileName { get; set; }

    public DateTime StartedAtUtc { get; set; }

    public DateTime? EndedAtUtc { get; set; }

    /// <summary>The guard who scanned it In, or the admin who ended it (D-063).</summary>
    public int? EndedByUserId { get; set; }

    public User? EndedBy { get; set; }

    /// <summary>Where the vehicle came back: the ending guard's lot, or the lot an admin chose; null = "Not at a lot".</summary>
    public int? ReturnLotId { get; set; }

    public ParkingLot? ReturnLot { get; set; }

    /// <summary>An admin's reason for ending the trip, sent to the starting guard (D-063).</summary>
    public string? EndNote { get; set; }

    /// <summary>When the next reminder is due (D-069); null once the trip has ended.</summary>
    public DateTime? NextReminderAtUtc { get; set; }

    public int ReminderCount { get; set; }

    public byte[] RowVersion { get; set; } = [];
}
