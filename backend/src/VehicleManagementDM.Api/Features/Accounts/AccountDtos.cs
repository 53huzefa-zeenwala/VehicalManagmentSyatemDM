using System.ComponentModel.DataAnnotations;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Accounts;

/// <summary>Fields shared by guard and admin accounts.</summary>
public class AccountRequest
{
    [Required(ErrorMessage = "Enter the full name.")]
    [StringLength(100, ErrorMessage = "The name can have at most 100 characters.")]
    public string FullName { get; init; } = string.Empty;

    [Required(ErrorMessage = "Enter a mobile number.")]
    [PhoneNumber]
    public string Mobile { get; init; } = string.Empty;

    [EmailAddress(ErrorMessage = "Enter a valid email address.")]
    [StringLength(256, ErrorMessage = "The email can have at most 256 characters.")]
    public string? Email { get; init; }
}

/// <summary>Every guard works at one lot, set by an admin (D-072).</summary>
public class GuardRequest : AccountRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Pick the guard's parking lot.")]
    public int LotId { get; init; }
}

public sealed class CreateGuardRequest : GuardRequest
{
    [Required(ErrorMessage = "Enter a password.")]
    [StringLength(PasswordRules.MaxLength, MinimumLength = PasswordRules.MinLength, ErrorMessage = PasswordRules.LengthMessage)]
    public string Password { get; init; } = string.Empty;
}

public sealed class UpdateGuardRequest : GuardRequest
{
    [Required(ErrorMessage = "rowVersion is required.")]
    public byte[]? RowVersion { get; init; }
}

public sealed class CreateAdminRequest : AccountRequest
{
    [Required(ErrorMessage = "Enter a password.")]
    [StringLength(PasswordRules.MaxLength, MinimumLength = PasswordRules.MinLength, ErrorMessage = PasswordRules.LengthMessage)]
    public string Password { get; init; } = string.Empty;
}

public sealed class UpdateAdminRequest : AccountRequest
{
    [Required(ErrorMessage = "rowVersion is required.")]
    public byte[]? RowVersion { get; init; }
}

public sealed class AccountStatusRequest
{
    public bool IsActive { get; init; }

    [Required(ErrorMessage = "rowVersion is required.")]
    public byte[]? RowVersion { get; init; }
}

public sealed class ResetPasswordRequest
{
    [Required(ErrorMessage = "Enter a new password.")]
    [StringLength(PasswordRules.MaxLength, MinimumLength = PasswordRules.MinLength, ErrorMessage = PasswordRules.LengthMessage)]
    public string NewPassword { get; init; } = string.Empty;
}

public sealed class GuardQuery : PageQuery
{
    /// <summary>Matches name, Guard ID or mobile.</summary>
    [StringLength(100)]
    public string? Search { get; init; }

    public bool? IsActive { get; init; }

    /// <summary>Guards working at this lot.</summary>
    public int? LotId { get; init; }
}

/// <summary>A guard account; <c>Lot</c> is null only for an account whose lot hasn't been set yet (D-072).</summary>
public sealed record GuardResponse(
    int Id,
    string LoginId,
    string FullName,
    string Mobile,
    string? Email,
    string? PhotoUrl,
    LotRef? Lot,
    bool IsActive,
    DateTime CreatedAtUtc,
    byte[] RowVersion);

public sealed record AdminResponse(
    int Id,
    string LoginId,
    string FullName,
    string Mobile,
    string? Email,
    string? PhotoUrl,
    bool IsActive,
    DateTime CreatedAtUtc,
    byte[] RowVersion);

/// <summary>
/// A person's profile (both apps' Profile, admin's guard and admin detail). <c>Lot</c>: the guard's lot (D-072).
/// <c>LastSeenAtUtc</c> and <c>AppVersion</c>: the last request from their app, at most 5 minutes stale (D-058). <c>Lockout</c> is shown to admins viewing someone else, never on one's own profile
/// (<c>auth/me/profile</c>, or an admin opening their own detail).
/// Recent trips: those the person started or ended, latest first; see <see cref="ProfileStats"/>.
/// </summary>
public sealed record ProfileResponse(
    int Id,
    string LoginId,
    UserRole Role,
    string FullName,
    string Mobile,
    string? Email,
    string? PhotoUrl,
    LotRef? Lot,
    bool IsActive,
    DateTime MemberSinceUtc,
    DateTime? LastSeenAtUtc,
    string? AppVersion,
    AccountLockout? Lockout,
    ProfileStats ThisMonth,
    ProfileStats AllTime,
    IReadOnlyList<TripSummaryResponse> RecentTrips);

/// <summary>
/// Activity in a period (this GST month, or all time): trips the person started (scanned Out; guards only) and trips
/// they ended (a guard's In scans; an admin's ended forgotten trips, D-063).
/// </summary>
public sealed record ProfileStats(int Started, int Ended);

/// <summary>Failed sign-ins since the last good one, and when a current lock-out ends (AUTH-04).</summary>
public sealed record AccountLockout(int FailedSignIns, DateTime? LockedUntilUtc);
