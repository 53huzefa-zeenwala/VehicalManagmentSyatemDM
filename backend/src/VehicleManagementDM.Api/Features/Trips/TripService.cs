using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Database;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Features.Trips.Dtos;
using VehicleManagementDM.Api.Features.Vehicles;

namespace VehicleManagementDM.Api.Features.Trips;

/// <summary>
/// Trip actions (TRP-01..09): by the driver; by admins ending a forgotten trip (D-063) or answering a driver's
/// emergency request (D-064). Every action runs in one transaction
/// under application locks on the staff member(s), vehicle(s) and trip involved, so two phones can never
/// take the same vehicle or start two trips for one person; the filtered unique indexes are the final guard.
/// </summary>
public sealed class TripService(
    AppDbContext db,
    FileStore fileStore,
    LotService lots,
    TripQueries queries,
    NotificationService notifications,
    TimeProvider timeProvider)
{
    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;

    /// <summary>Vehicle card for a scanned QR code or typed registration, and whether this staff member can start it now.</summary>
    public async Task<VehicleLookupResponse> LookupAsync(int staffId, VehicleLookupQuery query, CancellationToken cancellationToken)
    {
        var vehicle = await FindVehicleAsync(query.Qr, query.Registration, tracked: false, cancellationToken);
        // A transfer first: a vehicle on its way is also "not available", but the driver must be led to the transfer (D-062).
        var block = await TransferBlockAsync(vehicle, cancellationToken)
            ?? StartBlock(vehicle)
            ?? await ActiveTripBlockAsync(staffId, cancellationToken);
        return new VehicleLookupResponse(TripQueries.Card(vehicle), block is null, block);
    }

    /// <summary>Starts a trip: vehicle (scan or type) → destination → staff signature (TRP-01..03).</summary>
    public async Task<TripDetailResponse> StartAsync(int staffId, StartTripRequest request, CancellationToken cancellationToken)
    {
        var signature = DecodeSignature(request.SignaturePngBase64);
        var identified = await FindVehicleAsync(request.VehicleQrToken, request.VehicleRegistration, tracked: false, cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Staff(staffId), AppLocks.Vehicle(identified.Id));

        ThrowIfBlocked(await ActiveTripBlockAsync(staffId, cancellationToken));
        var vehicle = await LoadVehicleAsync(identified.Id, cancellationToken);
        ThrowIfBlocked(StartBlock(vehicle)); // the origin is always the active lot the vehicle is parked at (D-047)
        ThrowIfBlocked(await TransferBlockAsync(vehicle, cancellationToken));
        await EnsureDestinationAsync(request.DestinationLocationId, cancellationToken);

        var delay = await db.AppSettings.AsNoTracking().Select(s => s.ReminderDelayMinutes).SingleAsync(cancellationToken);
        var now = Now;
        var segment = new TripSegment { Seq = 1, Kind = SegmentKind.Start, StaffId = staffId, VehicleId = vehicle.Id, StartedAtUtc = now };
        var trip = new Trip
        {
            OriginLotId = vehicle.CurrentLotId!.Value,
            DestinationLocationId = request.DestinationLocationId,
            CurrentStaffId = staffId,
            CurrentVehicleId = vehicle.Id,
            StartedAtUtc = now,
            NextReminderAtUtc = now.AddMinutes(delay),
            Segments = [segment],
        };
        vehicle.Status = VehicleStatus.Active;
        vehicle.CurrentLotId = null;
        db.Trips.Add(trip);

        // The signature file only gets its final name once the trip is committed (D-034).
        await fileStore.SaveAsync(FileKind.Signature, new MemoryStream(signature), async name =>
        {
            segment.SignatureFileName = name;
            await db.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }, cancellationToken);

        return await queries.GetDetailAsync(trip.Id, staffId, viewerIsAdmin: false, null, cancellationToken);
    }

    /// <summary>Changes the vehicle mid-trip; the same trip continues in a new segment (TRP-07, D-012).</summary>
    public async Task<TripDetailResponse> SwapVehicleAsync(int staffId, int tripId, SwapVehicleRequest request, CancellationToken cancellationToken)
    {
        var current = await LoadOwnActiveTripAsync(staffId, tripId, cancellationToken);
        var identified = await FindVehicleAsync(request.NewVehicleQrToken, request.NewVehicleRegistration, tracked: false, cancellationToken);
        if (identified.Id == current.CurrentVehicleId)
        {
            throw BadRequestException.ForField("newVehicleQrToken", "This is already the vehicle on this trip.");
        }

        if (request.OldVehicleLotId is { } oldLotId)
        {
            await EnsureActiveLotAsync(oldLotId, "oldVehicleLotId", cancellationToken);
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Staff(staffId), AppLocks.Trip(tripId), AppLocks.Vehicle(current.CurrentVehicleId), AppLocks.Vehicle(identified.Id));

        var trip = await LoadOwnActiveTripAsync(staffId, tripId, cancellationToken, tracked: true);
        var newVehicle = await LoadVehicleAsync(identified.Id, cancellationToken);
        ThrowIfBlocked(StartBlock(newVehicle));
        ThrowIfBlocked(await TransferBlockAsync(newVehicle, cancellationToken));
        var oldVehicle = await LoadVehicleAsync(trip.CurrentVehicleId, cancellationToken);

        var now = Now;
        CloseOpenSegment(trip, now);
        trip.Segments.Add(new TripSegment
        {
            Seq = trip.Segments.Max(s => s.Seq) + 1,
            Kind = SegmentKind.VehicleSwap,
            StaffId = staffId,
            VehicleId = newVehicle.Id,
            StartedAtUtc = now,
            Reason = Text.Clean(request.Reason),
            OutgoingVehicleLotId = request.OldVehicleLotId,
        });

        // The swapped-out vehicle is Available where staff left it; admins decide its status (D-043).
        oldVehicle.Status = VehicleStatus.Available;
        oldVehicle.CurrentLotId = request.OldVehicleLotId;
        newVehicle.Status = VehicleStatus.Active;
        newVehicle.CurrentLotId = null;
        trip.CurrentVehicleId = newVehicle.Id;

        var placeName = await PlaceNameAsync(request.OldVehicleLotId, cancellationToken);
        var released = notifications.Add(
            await notifications.ActiveAdminIdsAsync(cancellationToken),
            NotificationType.VehicleReleased,
            $"Vehicle swapped out: {oldVehicle.RegistrationNumber}",
            $"{oldVehicle.RegistrationNumber} was swapped out of trip {trip.Id} ({Text.Clean(request.Reason)}) and left {placeName}. Check its status.",
            "Trip",
            trip.Id);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(released, cancellationToken);
        return await queries.GetDetailAsync(tripId, staffId, viewerIsAdmin: false, null, cancellationToken);
    }

    /// <summary>
    /// Ends the trip at any active lot after the vehicle is confirmed by scan or registration (TRP-09).
    /// A full lot gives a warning, never a block (BR-09).
    /// </summary>
    public async Task<TripDetailResponse> EndAsync(int staffId, int tripId, EndTripRequest request, CancellationToken cancellationToken)
    {
        var current = await LoadOwnActiveTripAsync(staffId, tripId, cancellationToken);
        var scanned = await FindVehicleAsync(request.VehicleQrToken, request.VehicleRegistration, tracked: false, cancellationToken);
        if (scanned.Id != current.CurrentVehicleId)
        {
            throw new ConflictException(
                ErrorCodes.VehicleMismatch,
                "Different vehicle",
                $"You identified {scanned.RegistrationNumber}, but this trip's vehicle is {current.CurrentVehicle.RegistrationNumber}.");
        }

        var returnLot = await EnsureActiveLotAsync(request.ReturnLotId, "returnLotId", cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Staff(staffId), AppLocks.Trip(tripId), AppLocks.Vehicle(current.CurrentVehicleId));

        var trip = await LoadOwnActiveTripAsync(staffId, tripId, cancellationToken, tracked: true);
        var vehicle = await LoadVehicleAsync(trip.CurrentVehicleId, cancellationToken);
        var now = Now;
        CloseOpenSegment(trip, now);
        trip.Status = TripStatus.Ended;
        trip.EndedAtUtc = now;
        trip.ReturnLotId = returnLot.Id;
        trip.NextReminderAtUtc = null;
        vehicle.Status = VehicleStatus.Available;
        vehicle.CurrentLotId = returnLot.Id;
        await CloseOpenRequestAsync(trip.Id, null, now, cancellationToken);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var warnings = await CapacityWarningsAsync(returnLot.Id, vehicle.VehicleTypeId, cancellationToken);
        return await queries.GetDetailAsync(tripId, staffId, viewerIsAdmin: false, warnings, cancellationToken);
    }

    /// <summary>
    /// An admin ends a trip the driver forgot to end (D-063): end time now, the vehicle wherever the admin says (an
    /// active lot or "Not at a lot"), a reason the driver is sent. Hours run until now. Audited as "TripEnd".
    /// </summary>
    public async Task<TripDetailResponse> AdminEndAsync(int adminId, int tripId, AdminEndTripRequest request, CancellationToken cancellationToken)
    {
        var note = RequiredText(request.Note, "note", "The reason needs 3 to 500 characters.");
        var current = await TripPartiesAsync(tripId, cancellationToken) ?? throw new NotFoundException("Trip not found.");
        var lot = request.VehicleLotId is { } lotId ? await EnsureActiveLotAsync(lotId, "vehicleLotId", cancellationToken) : null;

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Staff(current.StaffId), AppLocks.Trip(tripId), AppLocks.Vehicle(current.VehicleId));
        var trip = await LoadLockedTripAsync(current, cancellationToken);

        var vehicle = await LoadVehicleAsync(trip.CurrentVehicleId, cancellationToken);
        var now = Now;
        CloseTrip(trip, vehicle, TripStatus.Ended, lot, adminId, now);
        trip.EndNote = note;
        await CloseOpenRequestAsync(trip.Id, adminId, now, cancellationToken);

        var notices = notifications.Add(
            [trip.CurrentStaffId],
            NotificationType.TripEndedByAdmin,
            $"Trip ended by an admin: {vehicle.RegistrationNumber}",
            $"{await NameAsync(adminId, cancellationToken)} ended your trip with {vehicle.RegistrationNumber}. Reason: {Sentence(note)} The vehicle is recorded {Where(lot)}.",
            "Trip",
            trip.Id);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);

        var warnings = lot is null ? null : await CapacityWarningsAsync(lot.Id, vehicle.VehicleTypeId, cancellationToken);
        return await queries.GetDetailAsync(tripId, adminId, viewerIsAdmin: true, warnings, cancellationToken);
    }

    // ----- Emergency requests (D-064) -----

    /// <summary>
    /// The driver asks the admins to cancel the ride or change the driver. Every active admin is notified; one request
    /// may be open per trip.
    /// </summary>
    public async Task<TripDetailResponse> SendRequestAsync(int staffId, int tripId, SendTripRequest request, CancellationToken cancellationToken)
    {
        var reason = RequiredText(request.Reason, "reason", "The reason needs 3 to 500 characters.");
        var kind = request.Kind!.Value;

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Trip(tripId));
        var trip = await LoadOwnActiveTripAsync(staffId, tripId, cancellationToken);
        if (await db.TripRequests.AnyAsync(r => r.TripId == tripId && r.Status == TripRequestStatus.Open, cancellationToken))
        {
            throw new ConflictException(
                ErrorCodes.RequestAlreadyOpen,
                "Request already sent",
                "Your last request is still waiting for an admin. You'll be notified when they answer.");
        }

        db.TripRequests.Add(new TripRequest
        {
            TripId = tripId,
            Kind = kind,
            Reason = reason,
            RequestedByUserId = staffId,
            CreatedAtUtc = Now,
        });
        var registration = trip.CurrentVehicle.RegistrationNumber;
        var asks = kind == TripRequestKind.CancelRide ? "to cancel the trip" : "for another driver to take over the trip";
        var notices = notifications.Add(
            await notifications.ActiveAdminIdsAsync(cancellationToken),
            NotificationType.TripRequestOpened,
            $"Emergency request: {registration}",
            $"{await NameAsync(staffId, cancellationToken)} asks {asks} with {registration}. Reason: {Sentence(reason)}",
            "Trip",
            tripId);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await queries.GetDetailAsync(tripId, staffId, viewerIsAdmin: false, null, cancellationToken);
    }

    /// <summary>
    /// An admin cancels the trip as the driver asked: now, the vehicle wherever the admin says. Hours still count
    /// (BR-07). Audited as "TripCancel".
    /// </summary>
    public async Task<TripDetailResponse> CancelByRequestAsync(int adminId, int requestId, CancelTripRequest request, CancellationToken cancellationToken)
    {
        var note = RequiredText(request.Note, "note", "The note needs 3 to 500 characters.");
        var current = await RequestPartiesAsync(requestId, cancellationToken);
        var lot = request.VehicleLotId is { } lotId ? await EnsureActiveLotAsync(lotId, "vehicleLotId", cancellationToken) : null;

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Staff(current.StaffId), AppLocks.Trip(current.TripId), AppLocks.Vehicle(current.VehicleId));
        var open = await LoadOpenRequestAsync(requestId, TripRequestKind.CancelRide, cancellationToken);
        var trip = await LoadLockedTripAsync(current, cancellationToken);

        var vehicle = await LoadVehicleAsync(trip.CurrentVehicleId, cancellationToken);
        var now = Now;
        CloseTrip(trip, vehicle, TripStatus.Cancelled, lot, adminId, now);
        trip.CancelCategory = request.Category;
        trip.CancelNote = note;
        Resolve(open, TripRequestStatus.Done, adminId, note, now);

        var notices = notifications.Add(
            [trip.CurrentStaffId],
            NotificationType.TripRequestDone,
            $"Trip cancelled: {vehicle.RegistrationNumber}",
            $"{await NameAsync(adminId, cancellationToken)} cancelled your trip with {vehicle.RegistrationNumber} as you asked. Note: {Sentence(note)} The vehicle is recorded {Where(lot)}.",
            "Trip",
            trip.Id);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);

        var warnings = lot is null ? null : await CapacityWarningsAsync(lot.Id, vehicle.VehicleTypeId, cancellationToken);
        return await queries.GetDetailAsync(trip.Id, adminId, viewerIsAdmin: true, warnings, cancellationToken);
    }

    /// <summary>
    /// An admin gives the trip to another driver as the driver asked: a hand-over segment starts now (D-012, D-064).
    /// The new driver must be active and not on a trip or driving a transfer (BR-02, D-026). Both drivers are told.
    /// </summary>
    public async Task<TripDetailResponse> ChangeDriverByRequestAsync(int adminId, int requestId, ChangeTripDriverRequest request, CancellationToken cancellationToken)
    {
        var note = Text.CleanOptional(request.Note);
        var current = await RequestPartiesAsync(requestId, cancellationToken);
        var target = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == request.NewDriverId, cancellationToken);
        if (target is null || target.Role != UserRole.Staff || !target.IsActive)
        {
            throw BadRequestException.ForField("newDriverId", "Pick an active staff member.");
        }

        if (target.Id == current.StaffId)
        {
            throw BadRequestException.ForField("newDriverId", $"{target.FullName} is already driving this trip.");
        }

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(
            cancellationToken,
            AppLocks.Staff(current.StaffId),
            AppLocks.Staff(target.Id),
            AppLocks.Trip(current.TripId),
            AppLocks.Vehicle(current.VehicleId));
        var open = await LoadOpenRequestAsync(requestId, TripRequestKind.ChangeDriver, cancellationToken);
        var trip = await LoadLockedTripAsync(current, cancellationToken);
        if (!await db.Users.AnyAsync(u => u.Id == target.Id && u.Role == UserRole.Staff && u.IsActive, cancellationToken))
        {
            throw BadRequestException.ForField("newDriverId", $"{target.FullName} was deactivated. Pick an active staff member.");
        }

        if (await db.IsStaffBusyAsync(target.Id, cancellationToken))
        {
            throw new ConflictException(ErrorCodes.DriverBusy, "Driver busy", $"{target.FullName} is on a trip or driving a transfer. Pick someone free.");
        }

        var now = Now;
        var previousDriverId = trip.CurrentStaffId;
        CloseOpenSegment(trip, now);
        trip.Segments.Add(new TripSegment
        {
            Seq = trip.Segments.Max(s => s.Seq) + 1,
            Kind = SegmentKind.HandOver,
            StaffId = target.Id,
            VehicleId = trip.CurrentVehicleId,
            StartedAtUtc = now,
            Reason = open.Reason,
        });
        trip.CurrentStaffId = target.Id;
        Resolve(open, TripRequestStatus.Done, adminId, note, now);

        var registration = await db.Vehicles.Where(v => v.Id == trip.CurrentVehicleId).Select(v => v.RegistrationNumber).SingleAsync(cancellationToken);
        var adminName = await NameAsync(adminId, cancellationToken);
        var noteText = note is null ? string.Empty : $" Note: {Sentence(note)}";
        var notices = notifications.Add(
            [previousDriverId],
            NotificationType.TripRequestDone,
            $"Trip handed over: {registration}",
            $"{adminName} gave your trip with {registration} to {target.FullName}, as you asked. You are no longer its driver.{noteText}",
            "Trip",
            trip.Id);
        notices.AddRange(notifications.Add(
            [target.Id],
            NotificationType.TripAssigned,
            $"You are now driving {registration}",
            $"{adminName} gave you the trip with {registration}. It is now your active trip; end it when you return the vehicle.{noteText}",
            "Trip",
            trip.Id));

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await queries.GetDetailAsync(trip.Id, adminId, viewerIsAdmin: true, null, cancellationToken);
    }

    /// <summary>An admin declines the request with a note the driver is sent; the trip continues (D-064).</summary>
    public async Task<TripDetailResponse> DismissRequestAsync(int adminId, int requestId, DismissTripRequest request, CancellationToken cancellationToken)
    {
        var note = RequiredText(request.Note, "note", "The note needs 3 to 500 characters.");
        var tripId = await db.TripRequests.Where(r => r.Id == requestId).Select(r => (int?)r.TripId).SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException("Request not found.");

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Trip(tripId));
        var open = await LoadOpenRequestAsync(requestId, kind: null, cancellationToken);
        Resolve(open, TripRequestStatus.Dismissed, adminId, note, Now);

        var registration = await db.Trips.Where(t => t.Id == tripId).Select(t => t.CurrentVehicle.RegistrationNumber).SingleAsync(cancellationToken);
        var asked = open.Kind == TripRequestKind.CancelRide ? "cancel" : "hand over";
        var notices = notifications.Add(
            [open.RequestedByUserId],
            NotificationType.TripRequestDismissed,
            $"Request declined: {registration}",
            $"{await NameAsync(adminId, cancellationToken)} declined your request to {asked} the trip with {registration}. Note: {Sentence(note)}",
            "Trip",
            tripId);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);
        return await queries.GetDetailAsync(tripId, adminId, viewerIsAdmin: true, null, cancellationToken);
    }

    // ----- Rules -----

    /// <summary>Why a vehicle can't leave a lot right now (BR-04), or null.</summary>
    private static Notice? StartBlock(Vehicle vehicle) => vehicle switch
    {
        { Status: VehicleStatus.Active } => new Notice(ErrorCodes.VehicleNotAvailable, $"{vehicle.RegistrationNumber} is already out on a trip or transfer."),
        { Status: VehicleStatus.UnderMaintenance } => new Notice(ErrorCodes.VehicleNotAvailable, $"{vehicle.RegistrationNumber} is under maintenance."),
        { Status: VehicleStatus.Inactive } => new Notice(ErrorCodes.VehicleNotAvailable, $"{vehicle.RegistrationNumber} is inactive."),
        { CurrentLot: null } => new Notice(ErrorCodes.VehicleNotAtLot, $"{vehicle.RegistrationNumber} isn't recorded at any parking lot. Ask an admin to place it."),
        { CurrentLot.IsActive: false } => new Notice(ErrorCodes.LotInactive, $"{vehicle.CurrentLot.Name} is inactive."),
        _ => null,
    };

    /// <summary>One vehicle at a time per staff member: an active trip or a transfer being driven (BR-02, D-026).</summary>
    private async Task<Notice?> ActiveTripBlockAsync(int staffId, CancellationToken cancellationToken) =>
        await db.IsStaffBusyAsync(staffId, cancellationToken)
            ? new Notice(ErrorCodes.StaffHasActiveTrip, "There is already an active trip or a transfer being driven. Finish it first.")
            : null;

    /// <summary>A vehicle with a pending or in-transit transfer can't start a trip.</summary>
    private async Task<Notice?> TransferBlockAsync(Vehicle vehicle, CancellationToken cancellationToken) =>
        await db.HasOpenTransferAsync(vehicle.Id, cancellationToken)
            ? new Notice(ErrorCodes.VehicleInTransfer, $"{vehicle.RegistrationNumber} is waiting for or on a transfer.")
            : null;

    private async Task<string> PlaceNameAsync(int? lotId, CancellationToken cancellationToken) =>
        lotId is { } id
            ? "at " + await db.ParkingLots.Where(l => l.Id == id).Select(l => l.Name).SingleAsync(cancellationToken)
            : "not at any lot";

    private static void ThrowIfBlocked(Notice? problem)
    {
        if (problem is not null)
        {
            throw new ConflictException(problem.Code, "Can't start this trip", problem.Message);
        }
    }

    private async Task<IReadOnlyList<Notice>> CapacityWarningsAsync(int lotId, int vehicleTypeId, CancellationToken cancellationToken)
    {
        var lot = await lots.GetAsync(lotId, includeInactive: true, cancellationToken);
        var typeRow = lot.ByType.SingleOrDefault(t => t.VehicleTypeId == vehicleTypeId);
        if (lot.Total.IsOverCapacity)
        {
            return [new Notice(ErrorCodes.LotFull, $"{lot.Name} is over capacity ({lot.Total.Occupied} of {lot.Total.Capacity}). The vehicle was still returned.")];
        }

        return typeRow is { Available: < 0 }
            ? [new Notice(ErrorCodes.LotFull, $"{lot.Name} has no free {typeRow.Type} spaces ({typeRow.Occupied} of {typeRow.Capacity}). The vehicle was still returned.")]
            : [];
    }

    // ----- Loading and locking -----

    private async Task<Trip> LoadOwnActiveTripAsync(int staffId, int tripId, CancellationToken cancellationToken, bool tracked = false)
    {
        var query = db.Trips.Include(t => t.Segments).Include(t => t.CurrentVehicle).AsQueryable();
        if (!tracked)
        {
            query = query.AsNoTracking();
        }

        var trip = await query.SingleOrDefaultAsync(t => t.Id == tripId, cancellationToken);
        if (trip is null || (trip.CurrentStaffId != staffId && trip.Segments.All(s => s.StaffId != staffId)))
        {
            throw new NotFoundException("Trip not found.");
        }

        if (trip.Status != TripStatus.Active)
        {
            throw new ConflictException(ErrorCodes.TripNotActive, "Trip already closed", "This trip has already ended or been cancelled.");
        }

        if (trip.CurrentStaffId != staffId)
        {
            throw new ForbiddenException("This trip was handed over to someone else.", ErrorCodes.NotYourTrip);
        }

        return trip;
    }

    private async Task<Vehicle> FindVehicleAsync(string? qrToken, string? registration, bool tracked, CancellationToken cancellationToken)
    {
        var vehicles = db.Vehicles.Include(v => v.VehicleType).ThenInclude(t => t.Category).Include(v => v.CurrentLot).AsQueryable();
        if (!tracked)
        {
            vehicles = vehicles.AsNoTracking();
        }

        Vehicle? vehicle;
        if (!string.IsNullOrWhiteSpace(qrToken))
        {
            var token = qrToken.Trim();
            vehicle = await vehicles.SingleOrDefaultAsync(v => v.QrToken == token, cancellationToken);
        }
        else
        {
            var key = VehicleService.RegistrationKey(registration ?? string.Empty);
            vehicle = key.Length == 0 ? null : await vehicles.SingleOrDefaultAsync(v => v.RegistrationKey == key, cancellationToken);
        }

        return vehicle ?? throw new NotFoundException(
            !string.IsNullOrWhiteSpace(qrToken) ? "This QR code doesn't belong to any vehicle." : "No vehicle has this registration number.",
            ErrorCodes.VehicleNotFound);
    }

    private Task<Vehicle> LoadVehicleAsync(int vehicleId, CancellationToken cancellationToken) =>
        db.Vehicles.Include(v => v.VehicleType).ThenInclude(t => t.Category).Include(v => v.CurrentLot)
            .SingleAsync(v => v.Id == vehicleId, cancellationToken);

    private async Task EnsureDestinationAsync(int locationId, CancellationToken cancellationToken)
    {
        var usable = await db.Locations.AsNoTracking()
            .Where(l => l.Id == locationId)
            .Select(l => (bool?)(l.IsActive && l.Area.IsActive))
            .SingleOrDefaultAsync(cancellationToken);
        if (usable != true)
        {
            throw BadRequestException.ForField("destinationLocationId", usable is null ? "This destination doesn't exist." : "This destination is no longer in use.");
        }
    }

    private async Task<ParkingLot> EnsureActiveLotAsync(int lotId, string field, CancellationToken cancellationToken)
    {
        var lot = await db.ParkingLots.AsNoTracking().SingleOrDefaultAsync(l => l.Id == lotId, cancellationToken)
            ?? throw BadRequestException.ForField(field, "This parking lot doesn't exist.");
        if (!lot.IsActive)
        {
            throw new ConflictException(ErrorCodes.LotInactive, "Lot inactive", $"{lot.Name} is inactive and can't be used (LOT-07).");
        }

        return lot;
    }

    private static void CloseOpenSegment(Trip trip, DateTime now) =>
        trip.Segments.Single(s => s.EndedAtUtc is null).EndedAtUtc = now;

    /// <summary>Closes a trip now (end or cancel) on an admin's behalf; the vehicle is left at [lot] or not at a lot.</summary>
    private static void CloseTrip(Trip trip, Vehicle vehicle, TripStatus status, ParkingLot? lot, int adminId, DateTime now)
    {
        CloseOpenSegment(trip, now);
        trip.Status = status;
        trip.EndedAtUtc = now;
        trip.ReturnLotId = lot?.Id;
        trip.EndedByUserId = adminId;
        trip.NextReminderAtUtc = null;
        vehicle.Status = VehicleStatus.Available;
        vehicle.CurrentLotId = lot?.Id;
    }

    /// <summary>A trip that ends closes its open emergency request (D-064); <paramref name="adminId"/> when an admin ended it.</summary>
    private async Task CloseOpenRequestAsync(int tripId, int? adminId, DateTime now, CancellationToken cancellationToken)
    {
        var open = await db.TripRequests.SingleOrDefaultAsync(r => r.TripId == tripId && r.Status == TripRequestStatus.Open, cancellationToken);
        if (open is not null)
        {
            Resolve(open, TripRequestStatus.Closed, adminId, null, now);
        }
    }

    private static void Resolve(TripRequest request, TripRequestStatus status, int? adminId, string? note, DateTime now)
    {
        request.Status = status;
        request.HandledByUserId = adminId;
        request.HandledAtUtc = now;
        request.OutcomeNote = note;
    }

    private sealed record TripParties(int TripId, int StaffId, int VehicleId);

    /// <summary>Who and what to lock for an admin action, read before locking and checked again after.</summary>
    private async Task<TripParties?> TripPartiesAsync(int tripId, CancellationToken cancellationToken) =>
        await db.Trips.AsNoTracking()
            .Where(t => t.Id == tripId)
            .Select(t => new TripParties(t.Id, t.CurrentStaffId, t.CurrentVehicleId))
            .SingleOrDefaultAsync(cancellationToken);

    private async Task<TripParties> RequestPartiesAsync(int requestId, CancellationToken cancellationToken) =>
        await db.TripRequests.AsNoTracking()
            .Where(r => r.Id == requestId)
            .Select(r => new TripParties(r.TripId, r.Trip.CurrentStaffId, r.Trip.CurrentVehicleId))
            .SingleOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Request not found.");

    /// <summary>
    /// The trip, tracked, once its locks are held: still active, with the driver and vehicle that were locked (a swap
    /// or hand-over may have committed in between).
    /// </summary>
    private async Task<Trip> LoadLockedTripAsync(TripParties locked, CancellationToken cancellationToken)
    {
        var trip = await db.Trips.Include(t => t.Segments).SingleAsync(t => t.Id == locked.TripId, cancellationToken);
        if (trip.Status != TripStatus.Active)
        {
            throw new ConflictException(ErrorCodes.TripNotActive, "Trip already closed", "This trip has already ended or been cancelled.");
        }

        if (trip.CurrentStaffId != locked.StaffId || trip.CurrentVehicleId != locked.VehicleId)
        {
            throw new ConflictException(ErrorCodes.ConcurrencyConflict, "Trip changed", "The trip's driver or vehicle changed just now. Reload it and try again.");
        }

        return trip;
    }

    /// <summary>The request, still open and (when <paramref name="kind"/> is given) asking for that action: admins do what the driver asked.</summary>
    private async Task<TripRequest> LoadOpenRequestAsync(int requestId, TripRequestKind? kind, CancellationToken cancellationToken)
    {
        var request = await db.TripRequests.SingleAsync(r => r.Id == requestId, cancellationToken);
        if (request.Status != TripRequestStatus.Open)
        {
            throw new ConflictException(ErrorCodes.RequestNotOpen, "Request already answered", "This request was already answered, or its trip has ended.");
        }

        if (kind is { } expected && request.Kind != expected)
        {
            var asked = request.Kind == TripRequestKind.CancelRide ? "cancel the ride" : "change the driver";
            throw new ConflictException(ErrorCodes.RequestKindMismatch, "Different request", $"The driver asked to {asked}. Do that, or decline the request.");
        }

        return request;
    }

    private Task<string> NameAsync(int userId, CancellationToken cancellationToken) =>
        db.Users.Where(u => u.Id == userId).Select(u => u.FullName).SingleAsync(cancellationToken);

    private static string Where(ParkingLot? lot) => lot is null ? "as not at a lot" : $"at {lot.Name}";

    /// <summary>Text quoted in a notification, ending with exactly one full stop (or its own ! or ?).</summary>
    private static string Sentence(string text) => text.EndsWith('.') || text.EndsWith('!') || text.EndsWith('?') ? text : text + ".";

    /// <summary>Cleaned text of at least 3 characters (validation checks the raw length, before cleaning).</summary>
    private static string RequiredText(string value, string field, string message)
    {
        var text = Text.Clean(value);
        return text.Length >= 3 ? text : throw BadRequestException.ForField(field, message);
    }

    /// <summary>Decodes the base64 signature; the file store then checks it is a real PNG within 512 KB.</summary>
    private static byte[] DecodeSignature(string base64)
    {
        var data = base64.Trim();
        var comma = data.IndexOf(',', StringComparison.Ordinal);
        if (data.StartsWith("data:", StringComparison.OrdinalIgnoreCase) && comma > 0)
        {
            data = data[(comma + 1)..];
        }

        try
        {
            return Convert.FromBase64String(data);
        }
        catch (FormatException)
        {
            throw new BadRequestException(
                ErrorCodes.InvalidFile,
                "The signature could not be read. Sign again.",
                new Dictionary<string, string[]> { ["signaturePngBase64"] = ["The signature could not be read. Sign again."] });
        }
    }
}
