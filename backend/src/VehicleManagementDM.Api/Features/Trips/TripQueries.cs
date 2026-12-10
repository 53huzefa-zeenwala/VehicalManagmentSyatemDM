using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Common.Time;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Trips;

/// <summary>Read side of trips: detail, lists, the guard's trips and the admin live view (TRP-05, TRP-10, TRP-12, D-072).</summary>
public sealed class TripQueries(AppDbContext db, TimeProvider timeProvider)
{
    /// <summary>How many Outs and Ins the guard's Home lists (D-076).</summary>
    private const int RecentActions = 5;

    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;

    /// <summary>
    /// A trip in full. Guards may only see trips they started or ended; anything else is "not found", so other trips
    /// can't be discovered (D-006). Guards see an open trip they are about to end through the scan instead.
    /// </summary>
    public async Task<TripDetailResponse> GetDetailAsync(int tripId, int viewerId, bool viewerIsAdmin, IReadOnlyList<Notice>? warnings, CancellationToken cancellationToken)
    {
        var trip = await db.Trips
            .AsNoTracking()
            .AsSplitQuery()
            .Include(t => t.OriginLot)
            .Include(t => t.MovedFromLot)
            .Include(t => t.ReturnLot)
            .Include(t => t.StartedBy)
            .Include(t => t.EndedBy)
            .Include(t => t.Vehicle).ThenInclude(v => v.VehicleType).ThenInclude(vt => vt.Category)
            .Include(t => t.Vehicle).ThenInclude(v => v.CurrentLot)
            .SingleOrDefaultAsync(t => t.Id == tripId, cancellationToken);

        if (trip is null || (!viewerIsAdmin && trip.StartedByUserId != viewerId && trip.EndedByUserId != viewerId))
        {
            throw new NotFoundException("Trip not found.");
        }

        IReadOnlyList<ReminderEntry> reminders = viewerIsAdmin
            ? (await db.ReminderLogs.AsNoTracking()
                    .Where(r => r.TripId == trip.Id)
                    .GroupBy(r => r.ReminderNumber)
                    .Select(g => new { Number = g.Key, SentAtUtc = g.Min(r => r.SentAtUtc) })
                    .OrderBy(r => r.Number)
                    .ToListAsync(cancellationToken))
                .Select(r => new ReminderEntry(r.Number, r.SentAtUtc))
                .ToList()
            : [];
        return new TripDetailResponse(
            trip.Id,
            trip.Status,
            trip.StartedAtUtc,
            trip.EndedAtUtc,
            trip.EndedAtUtc is { } ended ? (long)(ended - trip.StartedAtUtc).TotalSeconds : null,
            IsOverdue(trip, Now),
            trip.NextReminderAtUtc,
            Lot(trip.OriginLot),
            trip.MovedToOrigin,
            trip.MovedFromLot is null ? null : Lot(trip.MovedFromLot),
            Person(trip.StartedBy),
            Card(trip.Vehicle),
            trip.SignatureFileName is null ? null : FileStore.Url(FileKind.Signature, trip.SignatureFileName),
            trip.ReturnLot is null ? null : Lot(trip.ReturnLot),
            trip.EndedBy is null ? null : Person(trip.EndedBy),
            trip.EndedBy?.Role == UserRole.Admin,
            trip.EndNote,
            warnings ?? [],
            reminders);
    }

    /// <summary>Every open trip the guard started, overdue first, and those that ended today (GST), latest first (G-05).</summary>
    public async Task<GuardTripsResponse> GuardTripsAsync(int guardId, CancellationToken cancellationToken)
    {
        var now = Now;
        var mine = db.Trips.AsNoTracking().Where(t => t.StartedByUserId == guardId);
        var open = await Summaries(mine
                .Where(t => t.Status == TripStatus.Active)
                .OrderByDescending(t => t.ReminderCount > 0 || t.NextReminderAtUtc <= now)
                .ThenByDescending(t => t.StartedAtUtc))
            .ToListAsync(cancellationToken);

        var todayStart = Hours.GstDayStartUtc(DateOnly.FromDateTime(Gst.Now(timeProvider).DateTime));
        var outToday = await Summaries(mine
                .Where(t => t.StartedAtUtc >= todayStart)
                .OrderByDescending(t => t.StartedAtUtc)
                .ThenByDescending(t => t.Id))
            .ToListAsync(cancellationToken);
        var inToday = await Summaries(db.Trips.AsNoTracking()
                .Where(t => t.EndedByUserId == guardId && t.EndedAtUtc >= todayStart)
                .OrderByDescending(t => t.EndedAtUtc)
                .ThenByDescending(t => t.Id))
            .ToListAsync(cancellationToken);

        var endedToday = await Summaries(mine
                .Where(t => t.Status == TripStatus.Ended && t.EndedAtUtc >= todayStart)
                .OrderByDescending(t => t.EndedAtUtc)
                .ThenByDescending(t => t.Id))
            .ToListAsync(cancellationToken);

        // Home (D-076): the last Outs (trips they started) and Ins (trips they ended, whoever started them).
        var outs = await Summaries(mine.OrderByDescending(t => t.StartedAtUtc).ThenByDescending(t => t.Id).Take(RecentActions))
            .ToListAsync(cancellationToken);
        var ins = await Summaries(db.Trips.AsNoTracking()
                .Where(t => t.EndedByUserId == guardId)
                .OrderByDescending(t => t.EndedAtUtc)
                .ThenByDescending(t => t.Id)
                .Take(RecentActions))
            .ToListAsync(cancellationToken);
        var recent = outs.Select(t => new GuardActionResponse(GuardAction.Out, t.StartedAtUtc, t))
            .Concat(ins.Select(t => new GuardActionResponse(GuardAction.In, t.EndedAtUtc!.Value, t)))
            .OrderByDescending(a => a.AtUtc)
            .Take(RecentActions)
            .ToList();
        return new GuardTripsResponse(open, outToday, inToday, endedToday, recent);
    }

    /// <summary>The vehicle's open trip, if any, as a list row (the In scan).</summary>
    public Task<TripSummaryResponse?> OpenTripForVehicleAsync(int vehicleId, CancellationToken cancellationToken) =>
        Summaries(db.Trips.AsNoTracking().Where(t => t.VehicleId == vehicleId && t.Status == TripStatus.Active))
            .SingleOrDefaultAsync(cancellationToken);

    /// <summary>Trip history for admins (TRP-12), newest first, with filters.</summary>
    public Task<PagedResult<TripSummaryResponse>> ListAsync(TripQuery query, CancellationToken cancellationToken)
    {
        var trips = db.Trips.AsNoTracking();
        if (query.GuardId is { } guardId)
        {
            trips = trips.Where(t => t.StartedByUserId == guardId || t.EndedByUserId == guardId);
        }

        if (query.From is { } from)
        {
            var fromUtc = Hours.GstDayStartUtc(from);
            trips = trips.Where(t => t.StartedAtUtc >= fromUtc);
        }

        if (query.To is { } to)
        {
            var toUtc = Hours.GstDayStartUtc(to.AddDays(1));
            trips = trips.Where(t => t.StartedAtUtc < toUtc);
        }

        if (query.Status is { } status)
        {
            trips = trips.Where(t => t.Status == status);
        }

        if (query.VehicleId is { } vehicleId)
        {
            trips = trips.Where(t => t.VehicleId == vehicleId);
        }

        if (query.LotId is { } lotId)
        {
            trips = trips.Where(t => t.OriginLotId == lotId);
        }

        return Summaries(trips.OrderByDescending(t => t.StartedAtUtc).ThenByDescending(t => t.Id)).ToPageAsync(query, cancellationToken);
    }

    /// <summary>Every open trip, overdue first (TRP-05). The admin app reloads it every 30 s while on screen (D-065).</summary>
    public async Task<IReadOnlyList<TripSummaryResponse>> LiveAsync(LiveTripsQuery query, CancellationToken cancellationToken)
    {
        var now = Now;
        var trips = db.Trips.AsNoTracking().Where(t => t.Status == TripStatus.Active);
        if (query.LotId is { } lotId)
        {
            trips = trips.Where(t => t.OriginLotId == lotId);
        }

        if (query.TypeId is { } typeId)
        {
            trips = trips.Where(t => t.Vehicle.VehicleTypeId == typeId);
        }

        var ordered = trips
            .OrderByDescending(t => t.ReminderCount > 0 || t.NextReminderAtUtc <= now)
            .ThenBy(t => t.StartedAtUtc);
        return await Summaries(ordered).ToListAsync(cancellationToken);
    }

    /// <summary>
    /// The latest <paramref name="count"/> trips matching <paramref name="filter"/> (profiles): newest start first, or
    /// newest end first with <paramref name="byEnd"/> (trips an admin ended).
    /// </summary>
    public async Task<IReadOnlyList<TripSummaryResponse>> LatestAsync(
        Expression<Func<Trip, bool>> filter, int count, CancellationToken cancellationToken, bool byEnd = false)
    {
        var trips = db.Trips.AsNoTracking().Where(filter);
        var ordered = byEnd
            ? trips.OrderByDescending(t => t.EndedAtUtc).ThenByDescending(t => t.Id)
            : trips.OrderByDescending(t => t.StartedAtUtc).ThenByDescending(t => t.Id);
        return await Summaries(ordered.Take(count)).ToListAsync(cancellationToken);
    }

    /// <summary>The current GST calendar month as a UTC range [start, end).</summary>
    public (DateTime Start, DateTime End) CurrentMonthUtc()
    {
        var today = Gst.Now(timeProvider);
        var first = new DateOnly(today.Year, today.Month, 1);
        return (Hours.GstDayStartUtc(first), Hours.GstDayStartUtc(first.AddMonths(1)));
    }

    public static bool IsOverdue(Trip trip, DateTime nowUtc) =>
        trip.Status == TripStatus.Active && (trip.ReminderCount > 0 || trip.NextReminderAtUtc <= nowUtc);

    public static PersonRef Person(User user) =>
        new(user.Id, user.LoginId, user.FullName, user.PhotoFileName is null ? null : FileStore.Url(FileKind.PersonPhoto, user.PhotoFileName));

    public static VehicleCardResponse Card(Vehicle vehicle) => new(
        vehicle.Id,
        vehicle.RegistrationNumber,
        vehicle.VehicleType.Category.Name,
        vehicle.VehicleType.Name,
        vehicle.Brand,
        vehicle.Model,
        vehicle.Colour,
        vehicle.PhotoFileName is null ? null : FileStore.Url(FileKind.VehiclePhoto, vehicle.PhotoFileName),
        vehicle.Status,
        vehicle.CurrentLot is null ? null : Lot(vehicle.CurrentLot));

    public static LotRef Lot(ParkingLot lot) => new(lot.Id, lot.Code, lot.Name);

    private IQueryable<TripSummaryResponse> Summaries(IQueryable<Trip> trips)
    {
        var now = Now;
        return trips.Select(t => new TripSummaryResponse(
            t.Id,
            t.Status,
            t.StartedAtUtc,
            t.EndedAtUtc,
            t.EndedAtUtc == null ? null : (long?)EF.Functions.DateDiffSecond(t.StartedAtUtc, t.EndedAtUtc.Value),
            t.Status == TripStatus.Active && (t.ReminderCount > 0 || t.NextReminderAtUtc <= now),
            new LotRef(t.OriginLot.Id, t.OriginLot.Code, t.OriginLot.Name),
            t.ReturnLot == null ? null : new LotRef(t.ReturnLot.Id, t.ReturnLot.Code, t.ReturnLot.Name),
            new PersonRef(
                t.StartedBy.Id,
                t.StartedBy.LoginId,
                t.StartedBy.FullName,
                t.StartedBy.PhotoFileName == null ? null : FileStore.Url(FileKind.PersonPhoto, t.StartedBy.PhotoFileName)),
            t.EndedBy == null
                ? null
                : new PersonRef(
                    t.EndedBy.Id,
                    t.EndedBy.LoginId,
                    t.EndedBy.FullName,
                    t.EndedBy.PhotoFileName == null ? null : FileStore.Url(FileKind.PersonPhoto, t.EndedBy.PhotoFileName)),
            t.EndedBy != null && t.EndedBy.Role == UserRole.Admin,
            new VehicleRef(t.Vehicle.Id, t.Vehicle.RegistrationNumber, t.Vehicle.VehicleType.Category.Name, t.Vehicle.VehicleType.Name)));
    }
}
