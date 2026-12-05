using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Features.Trips;

/// <summary>Rules shared by trips and transfers (BR-02, D-026).</summary>
public static class DutyRules
{
    /// <summary>
    /// Staff who are busy: an active trip, or driving an in-transit transfer. One person drives one vehicle at a
    /// time (BR-02, D-026). The single definition of "busy"; usable inside other queries.
    /// </summary>
    public static IQueryable<int> BusyStaffIds(this AppDbContext db) =>
        db.Trips.Where(t => t.Status == TripStatus.Active).Select(t => t.CurrentStaffId)
            .Concat(db.Transfers.Where(t => t.Status == TransferStatus.InTransit && t.DepartedByUserId != null).Select(t => t.DepartedByUserId!.Value));

    public static Task<bool> IsStaffBusyAsync(this AppDbContext db, int staffId, CancellationToken cancellationToken) =>
        db.BusyStaffIds().AnyAsync(id => id == staffId, cancellationToken);

    /// <summary>The vehicle has a pending or in-transit transfer, so it can't start a trip or be moved by hand.</summary>
    public static Task<bool> HasOpenTransferAsync(this AppDbContext db, int vehicleId, CancellationToken cancellationToken) =>
        db.Transfers.AnyAsync(
            t => t.VehicleId == vehicleId && (t.Status == TransferStatus.PendingDeparture || t.Status == TransferStatus.InTransit),
            cancellationToken);
}
