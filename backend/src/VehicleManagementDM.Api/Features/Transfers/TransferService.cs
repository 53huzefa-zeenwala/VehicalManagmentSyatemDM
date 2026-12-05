using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Database;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Common.Time;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Trips;
using VehicleManagementDM.Api.Features.Trips.Dtos;

namespace VehicleManagementDM.Api.Features.Transfers;

/// <summary>
/// Transfers between lots (TRF-01..07). Admins create them for a driver they choose, can change the driver until
/// departure, and cancel; only that driver sees the transfer and confirms departure and arrival (D-062).
/// The vehicle counts at the origin lot until it arrives (TRF-03).
/// </summary>
public sealed class TransferService(
    AppDbContext db,
    LotService lots,
    NotificationService notifications,
    TimeProvider timeProvider)
{
    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;

    public async Task<TransferResponse> CreateAsync(CreateTransferRequest request, int adminId, CancellationToken cancellationToken)
    {
        var toLot = await db.ParkingLots.AsNoTracking().SingleOrDefaultAsync(l => l.Id == request.ToLotId, cancellationToken)
            ?? throw BadRequestException.ForField("toLotId", "This parking lot doesn't exist.");
        if (!toLot.IsActive)
        {
            throw new ConflictException(ErrorCodes.LotInactive, "Lot inactive", $"{toLot.Name} is inactive and can't receive transfers (LOT-07).");
        }

        var driver = await FindDriverAsync(request.DriverId, cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Vehicle(request.VehicleId));

        var vehicle = await db.Vehicles.Include(v => v.CurrentLot).SingleOrDefaultAsync(v => v.Id == request.VehicleId, cancellationToken)
            ?? throw new NotFoundException("Vehicle not found.", ErrorCodes.VehicleNotFound);
        if (vehicle.Status != VehicleStatus.Available)
        {
            throw new ConflictException(
                ErrorCodes.VehicleNotAvailable,
                "Vehicle not available",
                $"{vehicle.RegistrationNumber} is {(vehicle.Status == VehicleStatus.Active ? "out on a trip or transfer" : vehicle.Status == VehicleStatus.UnderMaintenance ? "under maintenance" : "inactive")} and can't be transferred (VEH-03).");
        }

        if (vehicle.CurrentLotId is not { } fromLotId)
        {
            throw new ConflictException(ErrorCodes.VehicleNotAtLot, "Vehicle not at a lot", $"{vehicle.RegistrationNumber} isn't recorded at any lot. Place it first.");
        }

        if (fromLotId == toLot.Id)
        {
            throw BadRequestException.ForField("toLotId", $"{vehicle.RegistrationNumber} is already at {toLot.Name}.");
        }

        if (await db.HasOpenTransferAsync(vehicle.Id, cancellationToken))
        {
            throw new ConflictException(ErrorCodes.VehicleInTransfer, "Vehicle in transfer", $"{vehicle.RegistrationNumber} already has an open transfer.");
        }

        var transfer = new Transfer
        {
            VehicleId = vehicle.Id,
            FromLotId = fromLotId,
            ToLotId = toLot.Id,
            DriverId = driver.Id,
            Note = Text.CleanOptional(request.Note),
            CreatedByUserId = adminId,
            CreatedAtUtc = Now,
        };
        db.Transfers.Add(transfer);
        await db.SaveChangesAsync(cancellationToken);

        var notices = AssignedNotice(driver.Id, vehicle.RegistrationNumber, vehicle.CurrentLot!.Name, toLot.Name, transfer.Id);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await GetAsync(transfer.Id, await DriverWarningsAsync(driver, cancellationToken), cancellationToken);
    }

    /// <summary>
    /// Gives a transfer that hasn't departed to another driver (D-062). Both are told: the new driver gets the task,
    /// the previous one learns they no longer need to drive it.
    /// </summary>
    public async Task<TransferResponse> ChangeDriverAsync(int id, ChangeTransferDriverRequest request, CancellationToken cancellationToken)
    {
        var driver = await FindDriverAsync(request.DriverId, cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Transfer(id));
        var transfer = await FindAsync(id, cancellationToken);
        RequireStatus(transfer, TransferStatus.PendingDeparture, "The driver can only be changed before departure.");
        if (transfer.DriverId == driver.Id)
        {
            throw BadRequestException.ForField("driverId", $"{driver.FullName} is already the driver.");
        }

        var previousDriverId = transfer.DriverId;
        transfer.DriverId = driver.Id;
        var registration = transfer.Vehicle.RegistrationNumber;
        var notices = AssignedNotice(driver.Id, registration, transfer.FromLot.Name, transfer.ToLot.Name, transfer.Id);
        if (previousDriverId is { } previous)
        {
            notices.AddRange(notifications.Add(
                [previous],
                NotificationType.TransferReassigned,
                $"Transfer reassigned: {registration}",
                $"An admin gave the move of {registration} from {transfer.FromLot.Name} to {transfer.ToLot.Name} to another driver. You don't need to drive it.",
                null,
                null));
        }

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await GetAsync(id, await DriverWarningsAsync(driver, cancellationToken), cancellationToken);
    }

    /// <summary>Admins can cancel only before departure (TRF-06).</summary>
    public async Task<TransferResponse> CancelAsync(int id, int adminId, CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Transfer(id));
        var transfer = await FindAsync(id, cancellationToken);
        RequireStatus(transfer, TransferStatus.PendingDeparture, "Only a transfer that hasn't departed can be cancelled.");

        transfer.Status = TransferStatus.Cancelled;
        transfer.CancelledByUserId = adminId;
        transfer.CancelledAtUtc = Now;
        var notices = transfer.DriverId is { } driverId
            ? notifications.Add(
                [driverId],
                NotificationType.TransferCancelled,
                $"Transfer cancelled: {transfer.Vehicle.RegistrationNumber}",
                $"An admin cancelled the move of {transfer.Vehicle.RegistrationNumber} from {transfer.FromLot.Name} to {transfer.ToLot.Name}. Leave it where it is.",
                "Transfer",
                transfer.Id)
            : [];
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await GetAsync(id, null, cancellationToken);
    }

    /// <summary>
    /// The chosen driver confirms departure (TRF-02, D-062). They must not be on a trip or driving another transfer
    /// (D-026). The vehicle becomes Active but still counts at the origin (TRF-03).
    /// </summary>
    public async Task<TransferResponse> DepartAsync(int id, int staffId, CancellationToken cancellationToken)
    {
        var vehicleId = await db.Transfers.Where(t => t.Id == id).Select(t => (int?)t.VehicleId).SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("Transfer not found.");

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Transfer(id), AppLocks.Staff(staffId), AppLocks.Vehicle(vehicleId));

        var transfer = await FindAsync(id, cancellationToken);
        RequireDriver(transfer, staffId);
        RequireStatus(transfer, TransferStatus.PendingDeparture, "This transfer has already departed, arrived or been cancelled.");
        if (await db.IsStaffBusyAsync(staffId, cancellationToken))
        {
            throw new ConflictException(ErrorCodes.StaffHasActiveTrip, "Already driving", "You have an active trip or are driving another transfer. Finish it first (D-026).");
        }

        var vehicle = transfer.Vehicle;
        if (vehicle.Status != VehicleStatus.Available)
        {
            throw new ConflictException(ErrorCodes.VehicleNotAvailable, "Vehicle not available", $"{vehicle.RegistrationNumber} is no longer available. Ask an admin.");
        }

        if (vehicle.CurrentLotId != transfer.FromLotId)
        {
            throw new ConflictException(ErrorCodes.VehicleNotAtLot, "Vehicle moved", $"{vehicle.RegistrationNumber} is no longer at {transfer.FromLot.Name}. Ask an admin.");
        }

        var delay = await db.AppSettings.AsNoTracking().Select(s => s.ReminderDelayMinutes).SingleAsync(cancellationToken);
        var now = Now;
        transfer.Status = TransferStatus.InTransit;
        transfer.DepartedByUserId = staffId;
        transfer.DepartedAtUtc = now;
        transfer.NextReminderAtUtc = now.AddMinutes(delay);
        vehicle.Status = VehicleStatus.Active; // CurrentLotId stays the origin until arrival (TRF-03)
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return await GetAsync(id, null, cancellationToken);
    }

    /// <summary>The driver confirms arrival (TRF-04, D-062). A full lot gives a warning, never a block (BR-09).</summary>
    public async Task<TransferResponse> ArriveAsync(int id, int staffId, CancellationToken cancellationToken)
    {
        var vehicleId = await db.Transfers.Where(t => t.Id == id).Select(t => (int?)t.VehicleId).SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("Transfer not found.");

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Transfer(id), AppLocks.Vehicle(vehicleId));

        var transfer = await FindAsync(id, cancellationToken);
        RequireDriver(transfer, staffId);
        RequireStatus(transfer, TransferStatus.InTransit, "Only a transfer on the road can be confirmed as arrived.");

        transfer.Status = TransferStatus.Completed;
        transfer.ArrivedByUserId = staffId;
        transfer.ArrivedAtUtc = Now;
        transfer.NextReminderAtUtc = null;
        transfer.Vehicle.Status = VehicleStatus.Available;
        transfer.Vehicle.CurrentLotId = transfer.ToLotId;
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var warnings = await CapacityWarningsAsync(transfer.ToLotId, transfer.Vehicle.VehicleTypeId, cancellationToken);
        return await GetAsync(id, warnings, cancellationToken);
    }

    public async Task<TransferResponse> GetAsync(int id, IReadOnlyList<Notice>? warnings, CancellationToken cancellationToken) =>
        await GetAsync(id, warnings, driverId: null, cancellationToken);

    /// <summary>With <paramref name="driverId"/> (staff), only a transfer of theirs is found (D-062).</summary>
    public async Task<TransferResponse> GetAsync(int id, IReadOnlyList<Notice>? warnings, int? driverId, CancellationToken cancellationToken)
    {
        var transfer = await WithDetails(db.Transfers.AsNoTracking())
            .Where(t => driverId == null || t.DriverId == driverId)
            .SingleOrDefaultAsync(t => t.Id == id, cancellationToken)
            ?? throw new NotFoundException("Transfer not found.");
        return ToResponse(transfer, Now, warnings);
    }

    public async Task<PagedResult<TransferResponse>> ListAsync(TransferQuery query, CancellationToken cancellationToken)
    {
        var transfers = db.Transfers.AsNoTracking();
        if (query.Status is { } status)
        {
            transfers = transfers.Where(t => t.Status == status);
        }

        if (query.LotId is { } lotId)
        {
            transfers = transfers.Where(t => t.FromLotId == lotId || t.ToLotId == lotId);
        }

        if (query.VehicleId is { } vehicleId)
        {
            transfers = transfers.Where(t => t.VehicleId == vehicleId);
        }

        if (query.DriverId is { } driverId)
        {
            transfers = transfers.Where(t => t.DriverId == driverId);
        }

        if (query.From is { } from)
        {
            var fromUtc = Hours.GstDayStartUtc(from);
            transfers = transfers.Where(t => t.CreatedAtUtc >= fromUtc);
        }

        if (query.To is { } to)
        {
            var toUtc = Hours.GstDayStartUtc(to.AddDays(1));
            transfers = transfers.Where(t => t.CreatedAtUtc < toUtc);
        }

        var ordered = WithDetails(transfers).OrderByDescending(t => t.CreatedAtUtc).ThenByDescending(t => t.Id);
        var total = await ordered.CountAsync(cancellationToken);
        var page = await ordered.Skip((query.Page - 1) * query.PageSize).Take(query.PageSize).ToListAsync(cancellationToken);
        var now = Now;
        return new PagedResult<TransferResponse>(page.Select(t => ToResponse(t, now, null)).ToList(), query.Page, query.PageSize, total);
    }

    /// <summary>The latest <paramref name="count"/> transfers matching <paramref name="filter"/>, newest first (profiles).</summary>
    public async Task<IReadOnlyList<TransferResponse>> LatestAsync(Expression<Func<Transfer, bool>> filter, int count, CancellationToken cancellationToken)
    {
        var latest = await WithDetails(db.Transfers.AsNoTracking().Where(filter))
            .OrderByDescending(t => t.CreatedAtUtc).ThenByDescending(t => t.Id)
            .Take(count)
            .ToListAsync(cancellationToken);
        var now = Now;
        return latest.Select(t => ToResponse(t, now, null)).ToList();
    }

    /// <summary>The driver's open transfers (S-22, D-062).</summary>
    public async Task<TransferTasksResponse> TasksAsync(int driverId, CancellationToken cancellationToken)
    {
        var open = await WithDetails(db.Transfers.AsNoTracking())
            .Where(t => t.DriverId == driverId && (t.Status == TransferStatus.PendingDeparture || t.Status == TransferStatus.InTransit))
            .OrderBy(t => t.CreatedAtUtc)
            .ToListAsync(cancellationToken);
        var now = Now;
        return new TransferTasksResponse(
            open.Where(t => t.Status == TransferStatus.PendingDeparture).Select(t => ToResponse(t, now, null)).ToList(),
            open.Where(t => t.Status == TransferStatus.InTransit).Select(t => ToResponse(t, now, null)).ToList());
    }

    /// <summary>The driver's open transfer of a scanned vehicle, e.g. to confirm arrival at the destination.</summary>
    public async Task<TransferResponse> ByVehicleQrAsync(string qrToken, int driverId, CancellationToken cancellationToken)
    {
        var token = qrToken.Trim();
        var vehicleId = await db.Vehicles.Where(v => v.QrToken == token).Select(v => (int?)v.Id).SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("This QR code doesn't belong to any vehicle.", ErrorCodes.VehicleNotFound);
        var open = await db.Transfers
            .Where(t => t.VehicleId == vehicleId && (t.Status == TransferStatus.PendingDeparture || t.Status == TransferStatus.InTransit))
            .Select(t => new { t.Id, t.DriverId })
            .SingleOrDefaultAsync(cancellationToken);
        if (open is null)
        {
            throw new NotFoundException("This vehicle has no open transfer.");
        }

        if (open.DriverId != driverId)
        {
            throw new NotFoundException("This vehicle's transfer is assigned to another driver.");
        }

        return await GetAsync(open.Id, null, cancellationToken);
    }

    private async Task<Transfer> FindAsync(int id, CancellationToken cancellationToken) =>
        await db.Transfers
            .Include(t => t.Vehicle)
            .Include(t => t.FromLot)
            .Include(t => t.ToLot)
            .SingleOrDefaultAsync(t => t.Id == id, cancellationToken)
        ?? throw new NotFoundException("Transfer not found.");

    /// <summary>An active staff member, or a validation error on <c>driverId</c>.</summary>
    private async Task<User> FindDriverAsync(int driverId, CancellationToken cancellationToken)
    {
        var driver = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == driverId && u.Role == UserRole.Staff, cancellationToken)
            ?? throw BadRequestException.ForField("driverId", "This staff member doesn't exist.");
        return driver.IsActive
            ? driver
            : throw BadRequestException.ForField("driverId", $"{driver.FullName} is deactivated and can't drive transfers.");
    }

    /// <summary>The driver may be on a trip now: allowed, they depart once it's over (D-026 is checked at departure).</summary>
    private async Task<IReadOnlyList<Notice>> DriverWarningsAsync(User driver, CancellationToken cancellationToken) =>
        await db.IsStaffBusyAsync(driver.Id, cancellationToken)
            ? [new Notice(ErrorCodes.DriverBusy, $"{driver.FullName} is on a trip or driving another transfer right now. They can depart once it's finished.")]
            : [];

    private List<Notification> AssignedNotice(int driverId, string registration, string fromLot, string toLot, int transferId) =>
        notifications.Add(
            [driverId],
            NotificationType.TransferAwaitingDeparture,
            $"Transfer for you: {registration}",
            $"Move {registration} from {fromLot} to {toLot}. Confirm departure when you take it, and arrival when it's parked.",
            "Transfer",
            transferId);

    /// <summary>Other staff don't see someone else's transfer (D-062).</summary>
    private static void RequireDriver(Transfer transfer, int staffId)
    {
        if (transfer.DriverId != staffId)
        {
            throw new NotFoundException("Transfer not found.");
        }
    }

    private static void RequireStatus(Transfer transfer, TransferStatus expected, string message)
    {
        if (transfer.Status != expected)
        {
            throw new ConflictException(ErrorCodes.TransferInvalidState, "Not possible now", message);
        }
    }

    private async Task<IReadOnlyList<Notice>> CapacityWarningsAsync(int lotId, int vehicleTypeId, CancellationToken cancellationToken)
    {
        var lot = await lots.GetAsync(lotId, includeInactive: true, cancellationToken);
        if (lot.Total.IsOverCapacity)
        {
            return [new Notice(ErrorCodes.LotFull, $"{lot.Name} is over capacity ({lot.Total.Occupied} of {lot.Total.Capacity}). The vehicle was still received.")];
        }

        var typeRow = lot.ByType.SingleOrDefault(t => t.VehicleTypeId == vehicleTypeId);
        return typeRow is { Available: < 0 }
            ? [new Notice(ErrorCodes.LotFull, $"{lot.Name} has no free {typeRow.Type} spaces ({typeRow.Occupied} of {typeRow.Capacity}). The vehicle was still received.")]
            : [];
    }

    private static IQueryable<Transfer> WithDetails(IQueryable<Transfer> transfers) =>
        transfers
            .Include(t => t.Vehicle).ThenInclude(v => v.VehicleType).ThenInclude(vt => vt.Category)
            .Include(t => t.FromLot)
            .Include(t => t.ToLot)
            .Include(t => t.CreatedBy)
            .Include(t => t.Driver)
            .Include(t => t.DepartedBy)
            .Include(t => t.ArrivedBy)
            .Include(t => t.CancelledBy);

    private static TransferResponse ToResponse(Transfer t, DateTime now, IReadOnlyList<Notice>? warnings) => new(
        t.Id,
        t.Status,
        new VehicleRef(t.Vehicle.Id, t.Vehicle.RegistrationNumber, t.Vehicle.VehicleType.Category.Name, t.Vehicle.VehicleType.Name),
        new LotRef(t.FromLot.Id, t.FromLot.Code, t.FromLot.Name),
        new LotRef(t.ToLot.Id, t.ToLot.Code, t.ToLot.Name),
        t.Note,
        Person(t.CreatedBy),
        t.CreatedAtUtc,
        t.Driver is null ? null : Person(t.Driver),
        t.DepartedAtUtc,
        t.ArrivedBy is null ? null : Person(t.ArrivedBy),
        t.ArrivedAtUtc,
        t.CancelledBy is null ? null : Person(t.CancelledBy),
        t.CancelledAtUtc,
        t.DepartedAtUtc is { } departed ? (long)((t.ArrivedAtUtc ?? now) - departed).TotalSeconds : null,
        t.Status == TransferStatus.InTransit && (t.ReminderCount > 0 || t.NextReminderAtUtc <= now),
        warnings ?? []);

    private static StaffRef Person(User user) =>
        new(user.Id, user.LoginId, user.FullName, user.PhotoFileName is null ? null : FileStore.Url(FileKind.StaffPhoto, user.PhotoFileName));
}
