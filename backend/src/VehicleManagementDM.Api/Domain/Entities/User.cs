using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>An admin or guard account (DATABASE_DESIGN.md §3.1).</summary>
public class User : IHasTimestamps, IAuditable
{
    public int Id { get; set; }

    /// <summary>Generated login ID, stored upper-case: DM2600042 (guard) or ADM2600001 (admin).</summary>
    public string LoginId { get; set; } = string.Empty;

    public UserRole Role { get; set; }

    public string FullName { get; set; } = string.Empty;

    public string Mobile { get; set; } = string.Empty;

    public string? Email { get; set; }

    /// <summary>
    /// The guard's lot, set by an admin (D-072): every Out and In they record happens there. Null for admins, and for a
    /// guard whose lot isn't set yet (they can sign in but not scan).
    /// </summary>
    public int? LotId { get; set; }

    public ParkingLot? Lot { get; set; }

    /// <summary>API-generated file name only (D-034).</summary>
    public string? PhotoFileName { get; set; }

    /// <summary>Plain text by owner decision (D-051). Never returned by the API, logged or audited; compare with <c>Passwords.Matches</c>.</summary>
    public string Password { get; set; } = string.Empty;

    /// <summary>Changes on deactivation and password change or reset; ends every existing session (AUTH-07).</summary>
    public string SecurityStamp { get; set; } = NewSecurityStamp();

    public int FailedLoginCount { get; set; }

    public DateTime? LockoutEndUtc { get; set; }

    public bool IsActive { get; set; } = true;

    /// <summary>When an admin deleted the account (D-082): it can't sign in and is hidden from lists; history keeps its name.</summary>
    public DateTime? DeletedAtUtc { get; set; }

    public DateTime CreatedAtUtc { get; set; }

    public DateTime UpdatedAtUtc { get; set; }

    public byte[] RowVersion { get; set; } = [];

    public static string NewSecurityStamp() => Guid.NewGuid().ToString("N");
}
