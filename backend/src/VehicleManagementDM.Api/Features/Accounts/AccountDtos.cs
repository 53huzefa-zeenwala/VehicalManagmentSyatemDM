using System.ComponentModel.DataAnnotations;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Auth.Dtos;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Accounts;

/// <summary>Fields shared by staff and admin accounts.</summary>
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

/// <summary>Staff are the drivers (D-020) and aren't tied to any lot (D-047).</summary>
public class StaffRequest : AccountRequest
{
    [Required(ErrorMessage = "Enter the driving licence number.")]
    [StringLength(50, ErrorMessage = "The licence number can have at most 50 characters.")]
    public string LicenceNumber { get; init; } = string.Empty;
}

public sealed class CreateStaffRequest : StaffRequest
{
    [Required(ErrorMessage = "Enter a password.")]
    [StringLength(PasswordRules.MaxLength, MinimumLength = PasswordRules.MinLength, ErrorMessage = PasswordRules.LengthMessage)]
    public string Password { get; init; } = string.Empty;
}

public sealed class UpdateStaffRequest : StaffRequest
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

public sealed class StaffQuery : PageQuery
{
    /// <summary>Matches name, Staff ID or mobile.</summary>
    [StringLength(100)]
    public string? Search { get; init; }

    public bool? IsActive { get; init; }
}

/// <summary>A staff account. <c>IsBusy</c>: on a trip or driving a transfer right now (D-026).</summary>
public sealed record StaffResponse(
    int Id,
    string LoginId,
    string FullName,
    string Mobile,
    string? Email,
    string LicenceNumber,
    string? PhotoUrl,
    bool IsActive,
    bool IsBusy,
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
/// A person's profile (both apps' Profile, admin's staff and admin detail). <c>IsBusy</c>: on a trip or driving a
/// transfer now (staff; D-026). <c>LastSeenAtUtc</c> and <c>AppVersion</c>: the last request from their app, at most
/// 5 minutes stale (D-058). <c>Lockout</c> is shown to admins viewing someone else, never on one's own profile
/// (<c>auth/me/profile</c>, or an admin opening their own detail).
/// Stats and recent items depend on the role; see <see cref="ProfileStats"/>.
/// </summary>
public sealed record ProfileResponse(
    int Id,
    string LoginId,
    UserRole Role,
    string FullName,
    string Mobile,
    string? Email,
    string? LicenceNumber,
    string? PhotoUrl,
    bool IsActive,
    bool IsBusy,
    DateTime MemberSinceUtc,
    DateTime? LastSeenAtUtc,
    string? AppVersion,
    AccountLockout? Lockout,
    ProfileStats ThisMonth,
    ProfileStats AllTime,
    IReadOnlyList<TripSummaryResponse> RecentTrips,
    IReadOnlyList<TransferResponse> RecentTransfers);

/// <summary>
/// Activity in a period (this GST month, or all time).
/// Staff: trips taken part in, transfers driven, time driving trips and transfers (BR-06), emergency requests sent.
/// Admins: trips they ended or cancelled (D-063, D-064), transfers they created, requests they acted on or dismissed;
/// <c>Seconds</c> is 0. Recent trips and transfers follow the same meaning.
/// </summary>
public sealed record ProfileStats(int Trips, int Transfers, long Seconds, int Requests);

/// <summary>Failed sign-ins since the last good one, and when a current lock-out ends (AUTH-04).</summary>
public sealed record AccountLockout(int FailedSignIns, DateTime? LockedUntilUtc);
