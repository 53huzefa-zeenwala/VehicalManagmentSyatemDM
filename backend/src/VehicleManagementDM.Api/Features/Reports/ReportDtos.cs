using System.ComponentModel.DataAnnotations;
using System.Text.Json.Nodes;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Reports;

/// <summary>A GST date range, both days inclusive, at most 366 days (RPT-02).</summary>
public class ReportRange : IValidatableObject
{
    public const int MaxDays = 366;

    [Required(ErrorMessage = "Pick a start date.")]
    public DateOnly? From { get; init; }

    [Required(ErrorMessage = "Pick an end date.")]
    public DateOnly? To { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (From is { } from && To is { } to)
        {
            if (to < from)
            {
                yield return new ValidationResult("The end date is before the start date.", ["to"]);
            }
            else if (to.DayNumber - from.DayNumber + 1 > MaxDays)
            {
                yield return new ValidationResult($"Pick at most {MaxDays} days.", ["to"]);
            }
        }
    }
}

public sealed class VehicleHoursQuery : ReportRange
{
    /// <summary>Trips that started from, and transfers that left, this lot.</summary>
    public int? LotId { get; init; }

    public int? CategoryId { get; init; }

    public int? TypeId { get; init; }

    public int? VehicleId { get; init; }
}

public sealed class StaffHoursQuery : ReportRange
{
    public int? StaffId { get; init; }
}

public sealed class LotUtilizationQuery
{
    /// <summary>Optional GST date range for movement counts; defaults to today.</summary>
    public DateOnly? From { get; init; }

    public DateOnly? To { get; init; }

    public int? LotId { get; init; }
}

public sealed class AuditLogQuery : PageQuery
{
    public int? UserId { get; init; }

    [StringLength(40)]
    public string? EntityType { get; init; }

    public int? EntityId { get; init; }

    public DateOnly? From { get; init; }

    public DateOnly? To { get; init; }
}

// ----- Responses -----

public sealed record DaySeconds(DateOnly Date, long Seconds);

public sealed record VehicleHoursRow(VehicleRef Vehicle, long TripSeconds, long TransferSeconds, long TotalSeconds, IReadOnlyList<DaySeconds> Days);

public sealed record VehicleHoursReport(long TotalSeconds, int Vehicles, IReadOnlyList<VehicleHoursRow> Rows);

public sealed record StaffHoursRow(StaffRef Staff, int Trips, int Transfers, long TripSeconds, long TransferSeconds, long TotalSeconds, IReadOnlyList<DaySeconds> Days);

public sealed record StaffHoursReport(long TotalSeconds, int Staff, IReadOnlyList<StaffHoursRow> Rows);

public sealed record LotUtilizationRow(
    LotRef Lot,
    bool IsActive,
    OccupancyTotal Total,
    IReadOnlyList<OccupancyByType> ByType,
    int TripsStarted,
    int TripsReturned,
    int TransfersOut,
    int TransfersIn);

public sealed record LotUtilizationReport(DateOnly From, DateOnly To, IReadOnlyList<LotUtilizationRow> Rows);

public sealed record HourCount(int Hour, int Trips);

/// <summary>
/// A lot over capacity: the whole lot (<see cref="Category"/> and <see cref="Type"/> null) or one vehicle type
/// in it. A lot with both shows a row for each.
/// </summary>
public sealed record LotAttention(LotRef Lot, int Capacity, int Occupied, string? Category, string? Type);

/// <summary>What a vehicle is doing now, for the Parking view (D-065).</summary>
public enum ParkingActivityKind
{
    Trip,
    TransferWaiting,
    TransferOnTheWay,
}

/// <param name="Id">The trip or transfer.</param>
/// <param name="Place">Trip: its destination ("Area · Location"). Transfer: the lot it goes to.</param>
/// <param name="SinceUtc">Trip start, transfer departure, or when a waiting transfer was created.</param>
public sealed record ParkingActivity(ParkingActivityKind Kind, int Id, string? Driver, string Place, DateTime SinceUtc, bool IsOverdue);

public sealed record ParkingVehicle(int Id, string RegistrationNumber, string Category, string Type, VehicleStatus Status, ParkingActivity? Activity);

/// <summary>A lot with its occupancy and the vehicles counted there (a vehicle on its way out by transfer still counts at its lot, TRF-03).</summary>
public sealed record ParkingLotView(
    LotRef Lot,
    bool IsActive,
    OccupancyTotal Total,
    IReadOnlyList<OccupancyByType> ByType,
    IReadOnlyList<ParkingVehicle> Vehicles);

/// <summary>Live parking (D-065): every active lot (and an inactive one still holding vehicles), vehicles out on a trip, and vehicles not at a lot.</summary>
public sealed record ParkingResponse(
    IReadOnlyList<ParkingLotView> Lots,
    IReadOnlyList<ParkingVehicle> OnTrip,
    IReadOnlyList<ParkingVehicle> NotAtLot);

public sealed record NeedsAttention(
    int OverdueTrips,
    IReadOnlyList<TripSummaryResponse> OverdueTripList,
    int OverdueTransfers,
    int VehiclesNotAtLot,
    IReadOnlyList<VehicleRef> VehiclesNotAtLotList,
    IReadOnlyList<LotAttention> LotsOverCapacity,
    int TransfersWaiting,
    IReadOnlyList<TransferResponse> TransfersWaitingList,
    int OpenRequests,
    IReadOnlyList<TripRequestResponse> OpenRequestList);

/// <summary>Admin home (A-01, RPT-01). Figures are for the current GST day unless named otherwise.</summary>
public sealed record DashboardResponse(
    int OnTripNow,
    int TransfersInTransit,
    int TripsToday,
    long SecondsOutToday,
    int FreeSpaces,
    IReadOnlyList<HourCount> TripsPerHourToday,
    NeedsAttention NeedsAttention,
    IReadOnlyList<LotFill> LotFill);

/// <summary>
/// How full one active lot is now, for the dashboard's lot fill bars (D-070). <c>Occupied</c> can be above
/// <c>Capacity</c> (over capacity); <c>Capacity</c> can be 0 for a lot with no spaces set.
/// </summary>
public sealed record LotFill(int LotId, string Name, int Occupied, int Capacity);

public sealed record AuditUser(int Id, string LoginId, string FullName);

public sealed record AuditLogResponse(
    long Id,
    DateTime AtUtc,
    AuditUser User,
    string Action,
    string EntityType,
    int EntityId,
    JsonNode? Before,
    JsonNode? After);
