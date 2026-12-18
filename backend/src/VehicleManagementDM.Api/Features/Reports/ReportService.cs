using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Time;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Reports;

/// <summary>
/// Admin dashboard, on-screen reports and the audit log (RPT-01..04, AUD-02). Hours are the time vehicles spend out on
/// trips, split by GST calendar day (RPT-04). No exports (RPT-03).
/// </summary>
public sealed class ReportService(
    AppDbContext db,
    LotService lots,
    TripQueries tripQueries,
    TimeProvider timeProvider)
{
    private const int AttentionListSize = 20;

    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;

    /// <summary>A row for the lot when it is over its total, and one for each vehicle type over its own capacity.</summary>
    private static IEnumerable<LotAttention> OverCapacity(LotResponse lot)
    {
        var lotRef = new LotRef(lot.Id, lot.Code, lot.Name);
        if (lot.Total.IsOverCapacity)
        {
            yield return new LotAttention(lotRef, lot.Total.Capacity, lot.Total.Occupied, null, null);
        }

        foreach (var type in lot.ByType.Where(t => t.Available < 0))
        {
            yield return new LotAttention(lotRef, type.Capacity!.Value, type.Occupied, type.Category, type.Type);
        }
    }

    public async Task<DashboardResponse> DashboardAsync(CancellationToken cancellationToken)
    {
        var now = Now;
        var today = DateOnly.FromDateTime(Gst.Now(timeProvider).DateTime);
        var dayStart = Hours.GstDayStartUtc(today);
        var dayEnd = Hours.GstDayStartUtc(today.AddDays(1));

        var onTrip = await db.Trips.CountAsync(t => t.Status == TripStatus.Active, cancellationToken);

        var startsToday = await db.Trips.AsNoTracking()
            .Where(t => t.StartedAtUtc >= dayStart && t.StartedAtUtc < dayEnd)
            .Select(t => t.StartedAtUtc)
            .ToListAsync(cancellationToken);
        var perHour = Enumerable.Range(0, 24)
            .Select(hour => new HourCount(hour, startsToday.Count(s => Gst.FromUtc(s).Hour == hour)))
            .ToList();

        var secondsOut = (await db.Trips.AsNoTracking()
                .Where(t => t.StartedAtUtc < dayEnd && (t.EndedAtUtc == null || t.EndedAtUtc > dayStart))
                .Select(t => new { t.StartedAtUtc, t.EndedAtUtc })
                .ToListAsync(cancellationToken))
            .Sum(t => Hours.Overlap(t.StartedAtUtc, t.EndedAtUtc ?? now, dayStart, dayEnd));

        var activeLots = await lots.ListAsync(includeInactive: false, cancellationToken);
        var freeSpaces = activeLots.Sum(l => Math.Max(l.Total.Available, 0));
        var overCapacity = activeLots.SelectMany(OverCapacity).ToList();

        var live = await tripQueries.LiveAsync(new LiveTripsQuery(), cancellationToken);
        var overdue = live.Where(t => t.IsOverdue).ToList();

        var notAtLot = db.Vehicles.AsNoTracking().Where(v => v.CurrentLotId == null && v.Status != VehicleStatus.Active && v.DeletedAtUtc == null);
        var notAtLotCount = await notAtLot.CountAsync(cancellationToken);
        var notAtLotList = await notAtLot
            .OrderBy(v => v.RegistrationKey)
            .Take(AttentionListSize)
            .Select(v => new VehicleRef(v.Id, v.RegistrationNumber, v.VehicleType.Category.Name, v.VehicleType.Name))
            .ToListAsync(cancellationToken);

        var noLot = db.Users.AsNoTracking().Where(u => u.Role == UserRole.Guard && u.IsActive && u.LotId == null);
        var noLotCount = await noLot.CountAsync(cancellationToken);
        var noLotList = (await noLot.OrderBy(u => u.FullName).Take(AttentionListSize).ToListAsync(cancellationToken))
            .Select(TripQueries.Person)
            .ToList();

        return new DashboardResponse(
            onTrip,
            startsToday.Count,
            secondsOut,
            freeSpaces,
            perHour,
            new NeedsAttention(
                overdue.Count,
                overdue.Take(AttentionListSize).ToList(),
                notAtLotCount,
                notAtLotList,
                overCapacity,
                noLotCount,
                noLotList),
            // Fullest first (lots with no spaces set last), so the lots that need attention lead (D-070).
            activeLots
                .Select(l => new LotFill(l.Id, l.Name, l.Total.Occupied, l.Total.Capacity))
                .OrderByDescending(l => l.Capacity > 0 ? (double)l.Occupied / l.Capacity : -1)
                .ThenBy(l => l.Name, StringComparer.CurrentCultureIgnoreCase)
                .ToList());
    }

    /// <summary>
    /// Live parking (D-065): lots with their occupancy and vehicles, plus vehicles on a trip and not at a lot, in one
    /// call so the admin's 30-second refresh stays cheap. Vehicles are listed by registration.
    /// </summary>
    public async Task<ParkingResponse> ParkingAsync(CancellationToken cancellationToken)
    {
        var now = Now;
        var allLots = await lots.ListAsync(includeInactive: true, cancellationToken);
        var vehicles = await db.Vehicles.AsNoTracking()
            .Where(v => v.DeletedAtUtc == null)
            .OrderBy(v => v.RegistrationKey)
            .Select(v => new { v.Id, v.RegistrationNumber, Category = v.VehicleType.Category.Name, Type = v.VehicleType.Name, v.Status, v.CurrentLotId })
            .ToListAsync(cancellationToken);

        var trips = await db.Trips.AsNoTracking()
            .Where(t => t.Status == TripStatus.Active)
            .Select(t => new
            {
                t.VehicleId,
                Trip = new ParkingTrip(
                    t.Id,
                    t.StartedBy.FullName,
                    t.OriginLot.Name,
                    t.StartedAtUtc,
                    t.ReminderCount > 0 || t.NextReminderAtUtc <= now),
            })
            .ToDictionaryAsync(t => t.VehicleId, t => t.Trip, cancellationToken);

        var views = vehicles
            .Select(v => (v.CurrentLotId, v.Status, Vehicle: new ParkingVehicle(v.Id, v.RegistrationNumber, v.Category, v.Type, v.Status, trips.GetValueOrDefault(v.Id))))
            .ToList();
        var byLot = views.Where(v => v.CurrentLotId != null).ToLookup(v => v.CurrentLotId!.Value, v => v.Vehicle);
        return new ParkingResponse(
            allLots
                .Where(l => l.IsActive || byLot[l.Id].Any())
                .Select(l => new ParkingLotView(new LotRef(l.Id, l.Code, l.Name), l.IsActive, l.Total, l.ByType, byLot[l.Id].ToList()))
                .ToList(),
            views.Where(v => v.CurrentLotId == null && v.Status == VehicleStatus.Active).Select(v => v.Vehicle).ToList(),
            views.Where(v => v.CurrentLotId == null && v.Status != VehicleStatus.Active).Select(v => v.Vehicle).ToList());
    }

    /// <summary>R-1: running hours per vehicle (time out on trips), split by GST day.</summary>
    public async Task<VehicleHoursReport> VehicleHoursAsync(VehicleHoursQuery query, CancellationToken cancellationToken)
    {
        var (start, end) = Range(query);
        var now = Now;

        var trips = db.Trips.AsNoTracking()
            .Where(t => t.StartedAtUtc < end && (t.EndedAtUtc == null || t.EndedAtUtc > start));
        if (query.LotId is { } lotId)
        {
            trips = trips.Where(t => t.OriginLotId == lotId);
        }

        if (query.VehicleId is { } vehicleId)
        {
            trips = trips.Where(t => t.VehicleId == vehicleId);
        }

        if (query.TypeId is { } typeId)
        {
            trips = trips.Where(t => t.Vehicle.VehicleTypeId == typeId);
        }

        if (query.CategoryId is { } categoryId)
        {
            trips = trips.Where(t => t.Vehicle.VehicleType.CategoryId == categoryId);
        }

        var times = await trips
            .Select(t => new Interval(t.VehicleId, t.StartedAtUtc, t.EndedAtUtc ?? now))
            .ToListAsync(cancellationToken);

        var vehicleIds = times.Select(i => i.Key).Distinct().ToList();
        var vehicles = await db.Vehicles.AsNoTracking()
            .Where(v => vehicleIds.Contains(v.Id))
            .Select(v => new VehicleRef(v.Id, v.RegistrationNumber, v.VehicleType.Category.Name, v.VehicleType.Name))
            .ToDictionaryAsync(v => v.Id, cancellationToken);

        var rows = times
            .GroupBy(i => i.Key)
            .Select(g => new VehicleHoursRow(vehicles[g.Key], g.Count(), g.Sum(i => Hours.Overlap(i.Start, i.End, start, end)), Days(g, start, end)))
            .OrderByDescending(r => r.TotalSeconds)
            .ThenBy(r => r.Vehicle.RegistrationNumber)
            .ToList();
        return new VehicleHoursReport(rows.Sum(r => r.TotalSeconds), rows.Count, rows);
    }

    /// <summary>R-3: current occupancy per lot and type, plus vehicle movements in the period.</summary>
    public async Task<LotUtilizationReport> LotUtilizationAsync(LotUtilizationQuery query, CancellationToken cancellationToken)
    {
        var today = DateOnly.FromDateTime(Gst.Now(timeProvider).DateTime);
        var from = query.From ?? today;
        var to = query.To ?? from;
        if (to < from)
        {
            throw Common.Errors.BadRequestException.ForField("to", "The end date is before the start date.");
        }

        var start = Hours.GstDayStartUtc(from);
        var end = Hours.GstDayStartUtc(to.AddDays(1));
        var allLots = await lots.ListAsync(includeInactive: true, cancellationToken);
        var selected = allLots.Where(l => query.LotId is null || l.Id == query.LotId).ToList();
        var lotIds = selected.Select(l => l.Id).ToList();

        var started = await db.Trips.Where(t => lotIds.Contains(t.OriginLotId) && t.StartedAtUtc >= start && t.StartedAtUtc < end)
            .GroupBy(t => t.OriginLotId).Select(g => new { g.Key, Count = g.Count() }).ToDictionaryAsync(g => g.Key, g => g.Count, cancellationToken);
        var returned = await db.Trips.Where(t => t.Status == TripStatus.Ended && t.ReturnLotId != null && lotIds.Contains(t.ReturnLotId.Value) && t.EndedAtUtc >= start && t.EndedAtUtc < end)
            .GroupBy(t => t.ReturnLotId!.Value).Select(g => new { g.Key, Count = g.Count() }).ToDictionaryAsync(g => g.Key, g => g.Count, cancellationToken);

        var rows = selected.Select(l => new LotUtilizationRow(
            new LotRef(l.Id, l.Code, l.Name),
            l.IsActive,
            l.Total,
            l.ByType,
            started.GetValueOrDefault(l.Id),
            returned.GetValueOrDefault(l.Id))).ToList();
        return new LotUtilizationReport(from, to, rows);
    }

    /// <summary>R-4: the trip log (including trips ended by an admin), with the trip-list filters.</summary>
    public Task<PagedResult<TripSummaryResponse>> TripLogAsync(TripQuery query, CancellationToken cancellationToken) =>
        tripQueries.ListAsync(query, cancellationToken);

    /// <summary>AUD-02: admin changes, newest first, with before/after values.</summary>
    public async Task<PagedResult<AuditLogResponse>> AuditLogsAsync(AuditLogQuery query, CancellationToken cancellationToken)
    {
        var logs = db.AuditLogs.AsNoTracking();
        if (query.UserId is { } userId)
        {
            logs = logs.Where(a => a.UserId == userId);
        }

        if (!string.IsNullOrWhiteSpace(query.EntityType))
        {
            logs = logs.Where(a => a.EntityType == query.EntityType);
        }

        if (query.EntityId is { } entityId)
        {
            logs = logs.Where(a => a.EntityId == entityId);
        }

        if (query.From is { } from)
        {
            var fromUtc = Hours.GstDayStartUtc(from);
            logs = logs.Where(a => a.AtUtc >= fromUtc);
        }

        if (query.To is { } to)
        {
            var toUtc = Hours.GstDayStartUtc(to.AddDays(1));
            logs = logs.Where(a => a.AtUtc < toUtc);
        }

        var page = await logs
            .OrderByDescending(a => a.AtUtc).ThenByDescending(a => a.Id)
            .Join(db.Users, a => a.UserId, u => u.Id, (a, u) => new { Log = a, u.LoginId, u.FullName })
            .ToPageAsync(query, cancellationToken);
        return new PagedResult<AuditLogResponse>(
            page.Items.Select(x => new AuditLogResponse(
                x.Log.Id,
                x.Log.AtUtc,
                new AuditUser(x.Log.UserId, x.LoginId, x.FullName),
                x.Log.Action,
                x.Log.EntityType,
                x.Log.EntityId,
                x.Log.BeforeJson is null ? null : JsonNode.Parse(x.Log.BeforeJson),
                x.Log.AfterJson is null ? null : JsonNode.Parse(x.Log.AfterJson))).ToList(),
            page.Page,
            page.PageSize,
            page.TotalCount);
    }

    private static (DateTime Start, DateTime End) Range(ReportRange range) =>
        (Hours.GstDayStartUtc(range.From!.Value), Hours.GstDayStartUtc(range.To!.Value.AddDays(1)));

    private static IReadOnlyList<DaySeconds> Days(IEnumerable<Interval> intervals, DateTime start, DateTime end) =>
        intervals
            .SelectMany(i => Hours.SplitByGstDay(i.Start, i.End, start, end))
            .GroupBy(d => d.Day)
            .OrderBy(g => g.Key)
            .Select(g => new DaySeconds(g.Key, g.Sum(d => d.Seconds)))
            .ToList();

    private sealed record Interval(int Key, DateTime Start, DateTime End);
}
