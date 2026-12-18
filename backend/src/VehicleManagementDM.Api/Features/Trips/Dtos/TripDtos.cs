using System.ComponentModel.DataAnnotations;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;

namespace VehicleManagementDM.Api.Features.Trips.Dtos;

// ----- Requests -----

/// <summary>Starts a trip (Out, D-072): the vehicle by scanned QR token or, if the scan fails, typed registration (QR-05).</summary>
public sealed class StartTripRequest : IValidatableObject
{
    [StringLength(22, ErrorMessage = "The QR code is not valid.")]
    public string? VehicleQrToken { get; init; }

    [StringLength(30, ErrorMessage = "The registration number can have at most 30 characters.")]
    public string? VehicleRegistration { get; init; }

    /// <summary>
    /// Optional since D-086 (DM Guard no longer asks for one): the guard's signature as a base64 PNG (a
    /// "data:image/png;base64," prefix is allowed). Older DM Guard 2.0.x apps still send it; it is then checked and kept.
    /// </summary>
    public string? SignaturePngBase64 { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (string.IsNullOrWhiteSpace(VehicleQrToken) == string.IsNullOrWhiteSpace(VehicleRegistration))
        {
            yield return new ValidationResult("Scan the vehicle's QR code or type its registration number.", ["vehicleQrToken"]);
        }
    }
}

/// <summary>An admin ends a trip that was never scanned In (D-063). The end time is now.</summary>
public sealed class AdminEndTripRequest
{
    [Required(ErrorMessage = "Enter the reason. The guard who started the trip sees it.")]
    [StringLength(500, MinimumLength = 3, ErrorMessage = "The reason needs 3 to 500 characters.")]
    public string Note { get; init; } = string.Empty;

    /// <summary>Where the vehicle is now: an active lot, or null = "Not at a lot".</summary>
    public int? VehicleLotId { get; init; }
}

public sealed class VehicleLookupQuery : IValidatableObject
{
    [StringLength(22)]
    public string? Qr { get; init; }

    [StringLength(30)]
    public string? Registration { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (string.IsNullOrWhiteSpace(Qr) == string.IsNullOrWhiteSpace(Registration))
        {
            yield return new ValidationResult("Send either qr or registration.", ["qr"]);
        }
    }
}

public sealed class TripQuery : PageQuery
{
    /// <summary>First GST day (inclusive) of the trip start.</summary>
    public DateOnly? From { get; init; }

    /// <summary>Last GST day (inclusive) of the trip start.</summary>
    public DateOnly? To { get; init; }

    public TripStatus? Status { get; init; }

    /// <summary>Trips this guard started or ended.</summary>
    public int? GuardId { get; init; }

    public int? VehicleId { get; init; }

    /// <summary>Origin lot.</summary>
    public int? LotId { get; init; }
}

public sealed class LiveTripsQuery
{
    /// <summary>Origin lot.</summary>
    public int? LotId { get; init; }

    /// <summary>Vehicle type.</summary>
    public int? TypeId { get; init; }
}

// ----- Responses -----

/// <summary>A guard or admin named on a trip.</summary>
public sealed record PersonRef(int Id, string LoginId, string FullName, string? PhotoUrl);

public sealed record VehicleRef(int Id, string RegistrationNumber, string Category, string Type);

public sealed record VehicleCardResponse(
    int Id,
    string RegistrationNumber,
    string Category,
    string Type,
    string Brand,
    string Model,
    string Colour,
    string? PhotoUrl,
    VehicleStatus Status,
    LotRef? CurrentLot);

public sealed record Notice(string Code, string Message);

/// <summary>What scanning a vehicle leads to (D-072): Out = start a trip; In = end its open trip.</summary>
public enum ScanDirection
{
    Out,
    In,
}

/// <summary>
/// Result of scanning or typing a vehicle at the guard's lot (QR-05, QR-06, D-072).
/// <see cref="BlockReason"/>: why the guard can't go on (then the app offers "Scan another vehicle").
/// <see cref="MovesToYourLot"/> (Out): the vehicle is recorded elsewhere, or not at a lot, and starting moves it to
/// <see cref="YourLot"/> first. <see cref="OpenTrip"/> (In): the trip the guard would end.
/// <see cref="Space"/>: the vehicle type's spaces at the guard's lot, if the lot sets a capacity for it.
/// </summary>
public sealed record VehicleLookupResponse(
    VehicleCardResponse Vehicle,
    ScanDirection Direction,
    Notice? BlockReason,
    bool MovesToYourLot,
    TripSummaryResponse? OpenTrip,
    LotRef YourLot,
    OccupancyByType? Space);

/// <summary>
/// Full trip (guard and admin detail). <see cref="MovedFromLot"/> with <see cref="MovedToOrigin"/>: where the vehicle
/// was recorded before it was moved to the origin lot (null = "Not at a lot"). <see cref="EndedBy"/>: the guard who
/// scanned it In or, with <see cref="EndedByAdmin"/>, the admin who ended it and their <see cref="EndNote"/> (D-063).
/// <see cref="Reminders"/> are shown to admins only.
/// </summary>
public sealed record TripDetailResponse(
    int Id,
    TripStatus Status,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    long? TotalSeconds,
    bool IsOverdue,
    DateTime? NextReminderAtUtc,
    LotRef OriginLot,
    bool MovedToOrigin,
    LotRef? MovedFromLot,
    PersonRef StartedBy,
    VehicleCardResponse Vehicle,
    string? SignatureUrl,
    LotRef? ReturnLot,
    PersonRef? EndedBy,
    bool EndedByAdmin,
    string? EndNote,
    IReadOnlyList<Notice> Warnings,
    IReadOnlyList<ReminderEntry> Reminders);

/// <summary>One reminder sent for an overdue trip (D-069); shown to admins.</summary>
public sealed record ReminderEntry(int Number, DateTime SentAtUtc);

/// <summary>One row of a trip list (guard's trips, admin Live and Trips, trip log report).</summary>
public sealed record TripSummaryResponse(
    int Id,
    TripStatus Status,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    long? TotalSeconds,
    bool IsOverdue,
    LotRef OriginLot,
    LotRef? ReturnLot,
    PersonRef StartedBy,
    PersonRef? EndedBy,
    bool EndedByAdmin,
    VehicleRef Vehicle);

/// <summary>
/// The guard's trips (GST day): every open trip they started ("Total Out", G-05), the trips they started today, open
/// or back ("Today's Out", G-05, Home), and the trips they ended today ("In", Home), each newest first (D-078).
/// <see cref="EndedToday"/> and <see cref="Recent"/> are what DM Guard 2.0.0 shows; drop them once the minimum DM Guard
/// version is 2.0.1 or later.
/// </summary>
public sealed record GuardTripsResponse(
    IReadOnlyList<TripSummaryResponse> Open,
    IReadOnlyList<TripSummaryResponse> OutToday,
    IReadOnlyList<TripSummaryResponse> InToday,
    IReadOnlyList<TripSummaryResponse> EndedToday,
    IReadOnlyList<GuardActionResponse> Recent);

/// <summary>Out: the guard started the trip. In: the guard ended it.</summary>
public enum GuardAction
{
    Out,
    In,
}

/// <summary>One Out or In the guard recorded, at <paramref name="AtUtc"/>.</summary>
public sealed record GuardActionResponse(GuardAction Action, DateTime AtUtc, TripSummaryResponse Trip);
