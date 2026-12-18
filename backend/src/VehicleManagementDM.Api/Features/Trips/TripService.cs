using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Database;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Common.Time;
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
/// Trip actions (D-072): a guard scans a vehicle Out at their lot (no signature since D-086), a guard at any lot scans
/// it In, and an admin ends a trip that was never scanned In (D-063). Every action runs in one transaction under
/// application locks on the vehicle and trip, so two phones can never send one vehicle out twice or end one trip twice;
/// the filtered unique index on open trips is the final guard.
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

    /// <summary>
    /// The scanned or typed vehicle at the guard's lot: Out when it has no open trip, In when it has one, and whether
    /// the guard can go on (QR-05, QR-06).
    /// </summary>
    public async Task<VehicleLookupResponse> LookupAsync(int guardId, VehicleLookupQuery query, CancellationToken cancellationToken)
    {
        var lot = await GuardLotAsync(guardId, cancellationToken);
        var vehicle = await FindVehicleAsync(query.Qr, query.Registration, cancellationToken);
        var openTrip = await queries.OpenTripForVehicleAsync(vehicle.Id, cancellationToken);
        var direction = openTrip is null ? ScanDirection.Out : ScanDirection.In;
        var block = LotBlock(lot) ?? (direction == ScanDirection.Out ? OutBlock(vehicle) : null);

        var lotResponse = await lots.GetAsync(lot.Id, includeInactive: true, cancellationToken);
        return new VehicleLookupResponse(
            TripQueries.Card(vehicle),
            direction,
            block,
            direction == ScanDirection.Out && vehicle.CurrentLotId != lot.Id,
            openTrip,
            TripQueries.Lot(lot),
            lotResponse.ByType.SingleOrDefault(t => t.VehicleTypeId == vehicle.VehicleTypeId && t.Capacity is not null));
    }

    /// <summary>
    /// Out: the vehicle leaves the guard's lot (D-072). A vehicle recorded at another lot, or at none, is first moved to
    /// the guard's lot, and the trip records where it was. No signature is needed (D-086); one sent by an older DM Guard
    /// is still checked and stored.
    /// </summary>
    public async Task<TripDetailResponse> StartAsync(int guardId, StartTripRequest request, CancellationToken cancellationToken)
    {
        var signature = string.IsNullOrWhiteSpace(request.SignaturePngBase64) ? null : DecodeSignature(request.SignaturePngBase64);
        var lot = await GuardLotAsync(guardId, cancellationToken);
        ThrowIfBlocked(LotBlock(lot), "Can't start this trip");
        var identified = await FindVehicleAsync(request.VehicleQrToken, request.VehicleRegistration, cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Vehicle(identified.Id));

        var vehicle = await db.Vehicles.SingleAsync(v => v.Id == identified.Id, cancellationToken);
        if (vehicle.DeletedAtUtc is not null)
        {
            throw VehicleNotFound(request.VehicleQrToken); // deleted by an admin while this request waited for the lock (D-082)
        }

        if (await db.Trips.AnyAsync(t => t.VehicleId == vehicle.Id && t.Status == TripStatus.Active, cancellationToken))
        {
            throw new ConflictException(ErrorCodes.VehicleNotAvailable, "Already out", $"{vehicle.RegistrationNumber} is already out on a trip. Scan it again to end that trip.");
        }

        ThrowIfBlocked(OutBlock(vehicle), "Can't start this trip");

        var now = Now;
        var moved = vehicle.CurrentLotId != lot.Id;
        var trip = new Trip
        {
            VehicleId = vehicle.Id,
            OriginLotId = lot.Id,
            MovedToOrigin = moved,
            MovedFromLotId = moved ? vehicle.CurrentLotId : null,
            StartedByUserId = guardId,
            StartedAtUtc = now,
            NextReminderAtUtc = Gst.EndOfDayUtc(now), // overdue only if still open the next day (D-069)
        };
        vehicle.Status = VehicleStatus.Active;
        vehicle.CurrentLotId = null;
        db.Trips.Add(trip);

        if (signature is null)
        {
            await db.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
        }
        else
        {
            // The signature file only gets its final name once the trip is committed (D-034).
            await fileStore.SaveAsync(FileKind.Signature, new MemoryStream(signature), async name =>
            {
                trip.SignatureFileName = name;
                await db.SaveChangesAsync(cancellationToken);
                await transaction.CommitAsync(cancellationToken);
            }, cancellationToken);
        }

        return await queries.GetDetailAsync(trip.Id, guardId, viewerIsAdmin: false, null, cancellationToken);
    }

    /// <summary>
    /// In: any guard ends any open trip; the vehicle is returned to that guard's lot (D-072). A full lot gives a
    /// warning, never a block (BR-09).
    /// </summary>
    public async Task<TripDetailResponse> EndAsync(int guardId, int tripId, CancellationToken cancellationToken)
    {
        var lot = await GuardLotAsync(guardId, cancellationToken);
        ThrowIfBlocked(LotBlock(lot), "Can't end this trip");
        var vehicleId = await VehicleOfAsync(tripId, cancellationToken);

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Trip(tripId), AppLocks.Vehicle(vehicleId));
        var trip = await LoadActiveTripAsync(tripId, cancellationToken);
        Close(trip, lot.Id, guardId, Now);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        var warnings = await CapacityWarningsAsync(lot.Id, trip.Vehicle.VehicleTypeId, cancellationToken);
        return await queries.GetDetailAsync(tripId, guardId, viewerIsAdmin: false, warnings, cancellationToken);
    }

    /// <summary>
    /// An admin ends a trip that was never scanned In (D-063): end time now, the vehicle wherever the admin says (an
    /// active lot or "Not at a lot"), a reason the guard who started it is sent. Audited as "TripEnd".
    /// </summary>
    public async Task<TripDetailResponse> AdminEndAsync(int adminId, int tripId, AdminEndTripRequest request, CancellationToken cancellationToken)
    {
        var note = Text.Clean(request.Note);
        if (note.Length < 3)
        {
            throw BadRequestException.ForField("note", "The reason needs 3 to 500 characters.");
        }

        var vehicleId = await VehicleOfAsync(tripId, cancellationToken);
        var lot = request.VehicleLotId is { } lotId ? await EnsureActiveLotAsync(lotId, cancellationToken) : null;

        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.LockAsync(cancellationToken, AppLocks.Trip(tripId), AppLocks.Vehicle(vehicleId));
        var trip = await LoadActiveTripAsync(tripId, cancellationToken);
        Close(trip, lot?.Id, adminId, Now);
        trip.EndNote = note;

        var adminName = await db.Users.Where(u => u.Id == adminId).Select(u => u.FullName).SingleAsync(cancellationToken);
        var registration = trip.Vehicle.RegistrationNumber;
        var where = lot is null ? "as not at a lot" : $"at {lot.Name}";
        var notices = notifications.Add(
            [trip.StartedByUserId],
            NotificationType.TripEndedByAdmin,
            $"Trip ended by an admin: {registration}",
            $"{adminName} ended the trip you started with {registration}. Reason: {Sentence(note)} The vehicle is recorded {where}.",
            "Trip",
            trip.Id);

        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        await notifications.PushAsync(notices, cancellationToken);

        var warnings = lot is null ? null : await CapacityWarningsAsync(lot.Id, trip.Vehicle.VehicleTypeId, cancellationToken);
        return await queries.GetDetailAsync(tripId, adminId, viewerIsAdmin: true, warnings, cancellationToken);
    }

    // ----- Rules -----

    /// <summary>Why a vehicle with no open trip can't go out (BR-04), or null.</summary>
    private static Notice? OutBlock(Vehicle vehicle) => vehicle.Status switch
    {
        VehicleStatus.UnderMaintenance => new Notice(ErrorCodes.VehicleNotAvailable, $"{vehicle.RegistrationNumber} is under maintenance. Only an admin can change its status."),
        VehicleStatus.Inactive => new Notice(ErrorCodes.VehicleNotAvailable, $"{vehicle.RegistrationNumber} is inactive. Only an admin can change its status."),
        _ => null,
    };

    /// <summary>An inactive lot can't be used (LOT-07).</summary>
    private static Notice? LotBlock(ParkingLot lot) =>
        lot.IsActive ? null : new Notice(ErrorCodes.LotInactive, $"{lot.Name} is inactive. Ask an admin.");

    private static void ThrowIfBlocked(Notice? problem, string title)
    {
        if (problem is not null)
        {
            throw new ConflictException(problem.Code, title, problem.Message);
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

    /// <summary>Ends the trip now; the vehicle is Available at <paramref name="lotId"/>, or not at a lot.</summary>
    private static void Close(Trip trip, int? lotId, int endedByUserId, DateTime now)
    {
        trip.Status = TripStatus.Ended;
        trip.EndedAtUtc = now;
        trip.EndedByUserId = endedByUserId;
        trip.ReturnLotId = lotId;
        trip.NextReminderAtUtc = null;
        trip.Vehicle.Status = VehicleStatus.Available;
        trip.Vehicle.CurrentLotId = lotId;
    }

    // ----- Loading -----

    /// <summary>The guard's lot (D-072); a guard whose lot isn't set can't scan.</summary>
    private async Task<ParkingLot> GuardLotAsync(int guardId, CancellationToken cancellationToken) =>
        await db.Users.AsNoTracking().Where(u => u.Id == guardId).Select(u => u.Lot).SingleOrDefaultAsync(cancellationToken)
        ?? throw new ConflictException(ErrorCodes.GuardHasNoLot, "No lot set", "Your parking lot isn't set yet. Ask an admin to set it.");

    /// <summary>The trip's vehicle, read before locking (a trip's vehicle never changes).</summary>
    private async Task<int> VehicleOfAsync(int tripId, CancellationToken cancellationToken) =>
        await db.Trips.Where(t => t.Id == tripId).Select(t => (int?)t.VehicleId).SingleOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Trip not found.");

    /// <summary>The trip with its vehicle, tracked, once its locks are held; it must still be open.</summary>
    private async Task<Trip> LoadActiveTripAsync(int tripId, CancellationToken cancellationToken)
    {
        var trip = await db.Trips.Include(t => t.Vehicle).SingleAsync(t => t.Id == tripId, cancellationToken);
        return trip.Status == TripStatus.Active
            ? trip
            : throw new ConflictException(ErrorCodes.TripNotActive, "Trip already ended", $"This trip with {trip.Vehicle.RegistrationNumber} has already ended.");
    }

    /// <summary>The scanned or typed vehicle; a deleted one (D-082) is unknown.</summary>
    private async Task<Vehicle> FindVehicleAsync(string? qrToken, string? registration, CancellationToken cancellationToken)
    {
        var vehicles = db.Vehicles.AsNoTracking()
            .Where(v => v.DeletedAtUtc == null)
            .Include(v => v.VehicleType).ThenInclude(t => t.Category)
            .Include(v => v.CurrentLot);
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

        return vehicle ?? throw VehicleNotFound(qrToken);
    }

    private static NotFoundException VehicleNotFound(string? qrToken) => new(
        !string.IsNullOrWhiteSpace(qrToken) ? "This QR code doesn't belong to any vehicle." : "No vehicle has this registration number.",
        ErrorCodes.VehicleNotFound);

    private async Task<ParkingLot> EnsureActiveLotAsync(int lotId, CancellationToken cancellationToken)
    {
        var lot = await db.ParkingLots.AsNoTracking().SingleOrDefaultAsync(l => l.Id == lotId && l.DeletedAtUtc == null, cancellationToken)
            ?? throw BadRequestException.ForField("vehicleLotId", "This parking lot doesn't exist.");
        ThrowIfBlocked(LotBlock(lot), "Lot inactive");
        return lot;
    }

    /// <summary>Text quoted in a notification, ending with exactly one full stop (or its own ! or ?).</summary>
    private static string Sentence(string text) => text.EndsWith('.') || text.EndsWith('!') || text.EndsWith('?') ? text : text + ".";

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
