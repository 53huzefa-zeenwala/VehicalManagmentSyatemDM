using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Features.Lots.Dtos;

namespace VehicleManagementDM.Api.Features.Lots;

/// <summary>
/// Parking lots, capacities, baselines and occupancy (LOT-01..07, BR-05, DATABASE_DESIGN.md §4). Deleted lots (D-082)
/// are left out of everything here; trips and reports still name them.
/// </summary>
public sealed class LotService(AppDbContext db, TimeProvider timeProvider)
{
    /// <summary>
    /// Vehicles whose current lot is this one (parked, under maintenance or inactive; the same vehicles the occupancy
    /// counts), by registration (D-077). A guard may only list their own lot's.
    /// </summary>
    public async Task<IReadOnlyList<LotVehicleResponse>> VehiclesAsync(int lotId, int viewerId, bool viewerIsAdmin, CancellationToken cancellationToken)
    {
        if (!viewerIsAdmin)
        {
            var guardLotId = await db.Users.Where(u => u.Id == viewerId).Select(u => u.LotId).SingleOrDefaultAsync(cancellationToken);
            if (guardLotId != lotId)
            {
                throw new ForbiddenException("You can only see the vehicles at your own lot.");
            }
        }

        if (!await db.ParkingLots.AnyAsync(l => l.Id == lotId && l.DeletedAtUtc == null, cancellationToken))
        {
            throw new NotFoundException("Parking lot not found.");
        }

        return await db.Vehicles
            .AsNoTracking()
            .Where(v => v.CurrentLotId == lotId)
            .OrderBy(v => v.RegistrationKey)
            .Select(v => new LotVehicleResponse(
                v.Id,
                v.RegistrationNumber,
                v.VehicleTypeId,
                v.VehicleType.Category.Name,
                v.VehicleType.Name,
                v.Brand,
                v.Model,
                v.Colour,
                v.Status))
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<LotResponse>> ListAsync(bool includeInactive, CancellationToken cancellationToken)
    {
        var lots = await LotsWithCapacities()
            .Where(l => includeInactive || l.IsActive)
            .OrderBy(l => l.Name)
            .ToListAsync(cancellationToken);
        return await ToResponsesAsync(lots, cancellationToken);
    }

    public async Task<LotResponse> GetAsync(int id, bool includeInactive, CancellationToken cancellationToken)
    {
        var lot = await LotsWithCapacities().SingleOrDefaultAsync(l => l.Id == id, cancellationToken);
        if (lot is null || (!lot.IsActive && !includeInactive))
        {
            throw new NotFoundException("Parking lot not found.");
        }

        return (await ToResponsesAsync([lot], cancellationToken))[0];
    }

    public async Task<LotResponse> CreateAsync(LotRequest request, CancellationToken cancellationToken)
    {
        var lot = new ParkingLot();
        await ApplyAsync(lot, request, cancellationToken);
        db.ParkingLots.Add(lot);
        await db.SaveChangesAsync(cancellationToken);
        return await GetAsync(lot.Id, includeInactive: true, cancellationToken);
    }

    public async Task<LotResponse> UpdateAsync(int id, UpdateLotRequest request, CancellationToken cancellationToken)
    {
        var lot = await db.ParkingLots.Include(l => l.TypeCapacities).SingleOrDefaultAsync(l => l.Id == id && l.DeletedAtUtc == null, cancellationToken)
            ?? throw new NotFoundException("Parking lot not found.");
        db.ExpectRowVersion(lot, request.RowVersion);
        await ApplyAsync(lot, request, cancellationToken);
        db.Entry(lot).State = EntityState.Modified; // checks rowVersion even when only per-type rows changed
        await db.SaveChangesAsync(cancellationToken);
        return await GetAsync(lot.Id, includeInactive: true, cancellationToken);
    }

    /// <summary>Inactive lots can't be used to start or end trips, or be given to a guard (LOT-07).</summary>
    public async Task<LotResponse> SetStatusAsync(int id, LotStatusRequest request, CancellationToken cancellationToken)
    {
        var lot = await FindAsync(id, cancellationToken);
        db.ExpectRowVersion(lot, request.RowVersion);
        lot.IsActive = request.IsActive;
        await db.SaveChangesAsync(cancellationToken);
        return await GetAsync(lot.Id, includeInactive: true, cancellationToken);
    }

    /// <summary>
    /// Deletes a lot (D-082): inactive and gone from every list; trips that started or ended there keep its name. Its
    /// guards are left without a lot, so they can't scan until an admin sets one (D-095). Not while a vehicle is recorded
    /// there: it is moved to another lot first.
    /// </summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken)
    {
        var lot = await FindAsync(id, cancellationToken);
        var vehicles = await db.Vehicles.CountAsync(v => v.CurrentLotId == id && v.DeletedAtUtc == null, cancellationToken);
        if (vehicles > 0)
        {
            throw new ConflictException(
                ErrorCodes.LotInUse,
                "Lot in use",
                vehicles == 1
                    ? $"{lot.Name} still has 1 vehicle. Move it to another lot before deleting this one."
                    : $"{lot.Name} still has {vehicles} vehicles. Move them to another lot before deleting this one.");
        }

        // Loaded, not updated in bulk, so each guard's change is saved with the lot's and written to the audit log.
        foreach (var guard in await db.Users.Where(u => u.LotId == id).ToListAsync(cancellationToken))
        {
            guard.LotId = null;
        }

        lot.DeletedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        lot.IsActive = false;
        await db.SaveChangesAsync(cancellationToken);
    }

    private async Task<ParkingLot> FindAsync(int id, CancellationToken cancellationToken) =>
        await db.ParkingLots.SingleOrDefaultAsync(l => l.Id == id && l.DeletedAtUtc == null, cancellationToken)
        ?? throw new NotFoundException("Parking lot not found.");

    private IQueryable<ParkingLot> LotsWithCapacities() =>
        db.ParkingLots
            .AsNoTracking()
            .Where(l => l.DeletedAtUtc == null)
            .Include(l => l.TypeCapacities)
            .ThenInclude(c => c.VehicleType)
            .ThenInclude(t => t.Category);

    private async Task ApplyAsync(ParkingLot lot, LotRequest request, CancellationToken cancellationToken)
    {
        var typeIds = request.TypeCapacities.Select(c => c.VehicleTypeId).ToList();
        if (typeIds.Count != typeIds.Distinct().Count())
        {
            throw BadRequestException.ForField("typeCapacities", "Each vehicle type can appear only once.");
        }

        var knownTypes = await db.VehicleTypes
            .Where(t => typeIds.Contains(t.Id) && t.DeletedAtUtc == null && t.Category.DeletedAtUtc == null)
            .Select(t => t.Id)
            .ToListAsync(cancellationToken);
        if (knownTypes.Count != typeIds.Count)
        {
            throw BadRequestException.ForField("typeCapacities", "One of the vehicle types doesn't exist.");
        }

        lot.Code = request.Code.Trim().ToUpperInvariant();
        lot.Name = Text.Clean(request.Name);
        lot.Address = Text.Clean(request.Address);
        lot.ContactName = Text.Clean(request.ContactName);
        lot.ContactNumber = request.ContactNumber.Trim();
        lot.OpensAt = TimeOfDay.Parse(request.OpensAt);
        lot.ClosesAt = TimeOfDay.Parse(request.ClosesAt);
        lot.LotType = request.LotType!.Value;
        lot.TotalCapacity = request.TotalCapacity!.Value;
        lot.BaselineOccupied = request.BaselineOccupied;

        // Replace the per-type rows with exactly what the request lists.
        lot.TypeCapacities.RemoveAll(existing => !typeIds.Contains(existing.VehicleTypeId));
        foreach (var item in request.TypeCapacities)
        {
            var row = lot.TypeCapacities.SingleOrDefault(c => c.VehicleTypeId == item.VehicleTypeId);
            if (row is null)
            {
                row = new LotTypeCapacity { VehicleTypeId = item.VehicleTypeId };
                lot.TypeCapacities.Add(row);
            }

            row.Capacity = item.Capacity;
            row.BaselineOccupied = item.BaselineOccupied;
        }
    }

    /// <summary>
    /// Occupied = baseline + vehicles whose current lot is this lot (per type and in total, BR-05).
    /// That count includes parked inactive and under-maintenance vehicles.
    /// </summary>
    private async Task<IReadOnlyList<LotResponse>> ToResponsesAsync(IReadOnlyList<ParkingLot> lots, CancellationToken cancellationToken)
    {
        var lotIds = lots.Select(l => l.Id).ToList();
        var counts = await db.Vehicles
            .AsNoTracking()
            .Where(v => v.CurrentLotId != null && lotIds.Contains(v.CurrentLotId.Value))
            .GroupBy(v => new { LotId = v.CurrentLotId!.Value, v.VehicleTypeId })
            .Select(g => new { g.Key.LotId, g.Key.VehicleTypeId, Count = g.Count() })
            .ToListAsync(cancellationToken);

        var typeIdsWithoutCapacity = counts
            .Where(c => !lots.Single(l => l.Id == c.LotId).TypeCapacities.Any(t => t.VehicleTypeId == c.VehicleTypeId))
            .Select(c => c.VehicleTypeId)
            .Distinct()
            .ToList();
        var extraTypes = await db.VehicleTypes
            .AsNoTracking()
            .Where(t => typeIdsWithoutCapacity.Contains(t.Id))
            .Select(t => new { t.Id, t.Name, Category = t.Category.Name })
            .ToDictionaryAsync(t => t.Id, cancellationToken);

        return lots.Select(lot =>
        {
            var lotCounts = counts.Where(c => c.LotId == lot.Id).ToDictionary(c => c.VehicleTypeId, c => c.Count);

            var byType = lot.TypeCapacities
                .Select(c =>
                {
                    var occupied = c.BaselineOccupied + lotCounts.GetValueOrDefault(c.VehicleTypeId);
                    return new OccupancyByType(c.VehicleTypeId, c.VehicleType.Name, c.VehicleType.Category.Name, c.Capacity, c.BaselineOccupied, occupied, c.Capacity - occupied);
                })
                .Concat(lotCounts
                    .Where(pair => lot.TypeCapacities.All(c => c.VehicleTypeId != pair.Key))
                    .Select(pair => new OccupancyByType(pair.Key, extraTypes[pair.Key].Name, extraTypes[pair.Key].Category, null, 0, pair.Value, null)))
                .OrderBy(t => t.Category)
                .ThenBy(t => t.Type)
                .ToList();

            var occupiedTotal = lot.BaselineOccupied + lotCounts.Values.Sum();
            var available = lot.TotalCapacity - occupiedTotal;
            return new LotResponse(
                lot.Id,
                lot.Code,
                lot.Name,
                lot.Address,
                lot.ContactName,
                lot.ContactNumber,
                TimeOfDay.Format(lot.OpensAt),
                TimeOfDay.Format(lot.ClosesAt),
                lot.LotType,
                lot.IsActive,
                lot.BaselineOccupied,
                new OccupancyTotal(lot.TotalCapacity, occupiedTotal, available, available <= 0, available < 0),
                byType,
                lot.RowVersion);
        }).ToList();
    }
}
