import 'json.dart';
import 'models.dart';

// Admin-only shapes (API_DOCUMENTATION.md §4.3–4.13). `rowVersion` is the base64 concurrency token the API
// expects back on every edit; a stale one answers 409 CONCURRENCY_CONFLICT.

/// `GET vehicles/{id}` and the list rows of `GET vehicles`.
class VehicleDetail {
  const VehicleDetail({
    required this.id,
    required this.registrationNumber,
    required this.categoryId,
    required this.category,
    required this.vehicleTypeId,
    required this.type,
    required this.brand,
    required this.model,
    required this.colour,
    required this.status,
    required this.isNotAtLot,
    required this.qrToken,
    required this.rowVersion,
    this.photoUrl,
    this.currentLot,
    this.lastOutAtUtc,
    this.lastInAtUtc,
    this.createdAtUtc,
    this.updatedAtUtc,
  });

  factory VehicleDetail.fromJson(Json json) => VehicleDetail(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    categoryId: integer(json, 'categoryId'),
    category: str(json, 'category'),
    vehicleTypeId: integer(json, 'vehicleTypeId'),
    type: str(json, 'type'),
    brand: str(json, 'brand'),
    model: str(json, 'model'),
    colour: str(json, 'colour'),
    photoUrl: strOrNull(json, 'photoUrl'),
    status: enumOf(VehicleStatus.values, json['status'], VehicleStatus.inactive),
    currentLot: LotRef.maybe(json['currentLot']),
    isNotAtLot: boolean(json, 'isNotAtLot'),
    qrToken: str(json, 'qrToken'),
    lastOutAtUtc: utcOrNull(json, 'lastOutAtUtc'),
    lastInAtUtc: utcOrNull(json, 'lastInAtUtc'),
    createdAtUtc: utcOrNull(json, 'createdAtUtc'),
    updatedAtUtc: utcOrNull(json, 'updatedAtUtc'),
    rowVersion: str(json, 'rowVersion'),
  );

  final int id;
  final String registrationNumber;
  final int categoryId;
  final String category;
  final int vehicleTypeId;
  final String type;
  final String brand;
  final String model;
  final String colour;
  final String? photoUrl;
  final VehicleStatus status;

  /// Null when the vehicle is out on a trip or "Not at a lot".
  final LotRef? currentLot;

  /// Left somewhere other than a lot; an admin places it at a lot (VEH-05).
  final bool isNotAtLot;
  final String qrToken;

  /// Start of its latest trip and end of its latest ended trip (D-083); null if it has none.
  final DateTime? lastOutAtUtc;
  final DateTime? lastInAtUtc;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;
  final String rowVersion;

  VehicleRef get ref => VehicleRef(id: id, registrationNumber: registrationNumber, category: category, type: type);
}

/// One line of `GET vehicles/{id}/history`. Kind: Trip, or an admin action
/// (Create, Update, StatusChange, LocationResolve).
class VehicleHistoryEntry {
  const VehicleHistoryEntry({
    required this.atUtc,
    required this.kind,
    required this.description,
    this.endedAtUtc,
    this.durationSeconds,
    this.tripId,
  });

  factory VehicleHistoryEntry.fromJson(Json json) => VehicleHistoryEntry(
    atUtc: utc(json, 'atUtc'),
    endedAtUtc: utcOrNull(json, 'endedAtUtc'),
    kind: str(json, 'kind'),
    description: str(json, 'description'),
    durationSeconds: intOrNull(json, 'durationSeconds'),
    tripId: intOrNull(json, 'tripId'),
  );

  final DateTime atUtc;
  final DateTime? endedAtUtc;
  final String kind;
  final String description;
  final int? durationSeconds;
  final int? tripId;
}

/// `GET vehicles/qr-labels`: what the app needs to draw a QR label (D-040).
class QrLabel {
  const QrLabel({
    required this.vehicleId,
    required this.qrToken,
    required this.registrationNumber,
    required this.category,
    required this.type,
  });

  factory QrLabel.fromJson(Json json) => QrLabel(
    vehicleId: integer(json, 'vehicleId'),
    qrToken: str(json, 'qrToken'),
    registrationNumber: str(json, 'registrationNumber'),
    category: str(json, 'category'),
    type: str(json, 'type'),
  );

  final int vehicleId;
  final String qrToken;
  final String registrationNumber;
  final String category;
  final String type;
}

class VehicleTypeItem {
  const VehicleTypeItem({required this.id, required this.name, required this.isActive});

  factory VehicleTypeItem.fromJson(Json json) =>
      VehicleTypeItem(id: integer(json, 'id'), name: str(json, 'name'), isActive: json['isActive'] as bool? ?? true);

  final int id;
  final String name;
  final bool isActive;
}

/// `GET vehicle-categories`: a category with its types.
class VehicleCategory {
  const VehicleCategory({required this.id, required this.name, required this.isActive, required this.types});

  factory VehicleCategory.fromJson(Json json) => VehicleCategory(
    id: integer(json, 'id'),
    name: str(json, 'name'),
    isActive: json['isActive'] as bool? ?? true,
    types: asList(json['types'], VehicleTypeItem.fromJson),
  );

  final int id;
  final String name;
  final bool isActive;
  final List<VehicleTypeItem> types;
}

/// A guard account, `GET guards/{id}`.
class Guard {
  const Guard({
    required this.id,
    required this.loginId,
    required this.fullName,
    required this.mobile,
    required this.isActive,
    required this.rowVersion,
    this.email,
    this.photoUrl,
    this.lot,
    this.createdAtUtc,
  });

  factory Guard.fromJson(Json json) => Guard(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    fullName: str(json, 'fullName'),
    mobile: str(json, 'mobile'),
    email: strOrNull(json, 'email'),
    photoUrl: strOrNull(json, 'photoUrl'),
    lot: LotRef.maybe(json['lot']),
    isActive: boolean(json, 'isActive'),
    createdAtUtc: utcOrNull(json, 'createdAtUtc'),
    rowVersion: str(json, 'rowVersion'),
  );

  final int id;
  final String loginId;
  final String fullName;
  final String mobile;
  final String? email;
  final String? photoUrl;

  /// The lot the guard works at (D-072); null until an admin sets it (accounts from before 2.0).
  final LotRef? lot;
  final bool isActive;
  final DateTime? createdAtUtc;
  final String rowVersion;
}

/// An admin account, `GET admins/{id}`.
class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.loginId,
    required this.fullName,
    required this.mobile,
    required this.isActive,
    required this.rowVersion,
    this.email,
    this.photoUrl,
    this.createdAtUtc,
  });

  factory AdminAccount.fromJson(Json json) => AdminAccount(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    fullName: str(json, 'fullName'),
    mobile: str(json, 'mobile'),
    email: strOrNull(json, 'email'),
    photoUrl: strOrNull(json, 'photoUrl'),
    isActive: boolean(json, 'isActive'),
    createdAtUtc: utcOrNull(json, 'createdAtUtc'),
    rowVersion: str(json, 'rowVersion'),
  );

  final int id;
  final String loginId;
  final String fullName;
  final String mobile;
  final String? email;
  final String? photoUrl;
  final bool isActive;
  final DateTime? createdAtUtc;
  final String rowVersion;
}

/// `GET settings` (SET-01).
class AppSettings {
  const AppSettings({
    required this.guardIdPrefix,
    required this.reminderRepeatMinutes,
    required this.rowVersion,
    this.minGuardAppVersion,
    this.minAdminAppVersion,
  });

  factory AppSettings.fromJson(Json json) => AppSettings(
    guardIdPrefix: str(json, 'guardIdPrefix'),
    reminderRepeatMinutes: integer(json, 'reminderRepeatMinutes'),
    minGuardAppVersion: strOrNull(json, 'minGuardAppVersion'),
    minAdminAppVersion: strOrNull(json, 'minAdminAppVersion'),
    rowVersion: str(json, 'rowVersion'),
  );

  final String guardIdPrefix;

  /// Minutes between reminders once a trip is overdue (from the end of the day it started, D-069).
  final int reminderRepeatMinutes;

  /// Oldest DM Guard / DM Admin version allowed (D-058); null = no minimum.
  final String? minGuardAppVersion;
  final String? minAdminAppVersion;
  final String rowVersion;
}

/// Compares "major.minor.patch" versions (missing parts count as 0): negative when [a] is older than [b].
int compareAppVersions(String a, String b) {
  List<int> parts(String v) => [for (final p in v.split(RegExp(r'[-+ ]')).first.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < 3; i++) {
    final diff = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (diff != 0) {
      return diff;
    }
  }
  return 0;
}

/// How many active people use one app version.
class VersionUsage {
  const VersionUsage({required this.version, required this.people});

  factory VersionUsage.fromJson(Json json) =>
      VersionUsage(version: str(json, 'version'), people: integer(json, 'people'));

  final String version;
  final int people;
}

/// `GET settings/app-versions` (D-058): versions in use per app, newest first, and how many active people have
/// not reported one yet (not signed in since, or an older app). A minimum is always picked from these.
class AppVersions {
  const AppVersions({required this.guard, required this.guardNotSeen, required this.admin, required this.adminNotSeen});

  factory AppVersions.fromJson(Json json) => AppVersions(
    guard: asList(json['guard'], VersionUsage.fromJson),
    guardNotSeen: integer(json, 'guardNotSeen'),
    admin: asList(json['admin'], VersionUsage.fromJson),
    adminNotSeen: integer(json, 'adminNotSeen'),
  );

  final List<VersionUsage> guard;
  final int guardNotSeen;
  final List<VersionUsage> admin;
  final int adminNotSeen;
}

/// One row of `GET audit-logs` (AUD-02). Before/after hold only the changed fields (passwords never appear).
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.atUtc,
    required this.user,
    required this.action,
    required this.entityType,
    required this.entityId,
    this.before,
    this.after,
  });

  factory AuditEntry.fromJson(Json json) => AuditEntry(
    id: integer(json, 'id'),
    atUtc: utc(json, 'atUtc'),
    user: PersonRef.fromJson(asJson(json['user'])),
    action: str(json, 'action'),
    entityType: str(json, 'entityType'),
    entityId: integer(json, 'entityId'),
    before: json['before'] is Map<String, Object?> ? json['before']! as Json : null,
    after: json['after'] is Map<String, Object?> ? json['after']! as Json : null,
  );

  final int id;
  final DateTime atUtc;
  final PersonRef user;
  final String action;
  final String entityType;
  final int entityId;
  final Json? before;
  final Json? after;
}

class HourCount {
  const HourCount({required this.hour, required this.trips});

  factory HourCount.fromJson(Json json) => HourCount(hour: integer(json, 'hour'), trips: integer(json, 'trips'));

  final int hour;
  final int trips;
}

/// A lot over capacity: the whole lot, or one vehicle type in it ([type] set). A lot can have both.
class LotAttention {
  const LotAttention({required this.lot, required this.capacity, required this.occupied, this.category, this.type});

  factory LotAttention.fromJson(Json json) => LotAttention(
    lot: LotRef.fromJson(asJson(json['lot'])),
    capacity: integer(json, 'capacity'),
    occupied: integer(json, 'occupied'),
    category: strOrNull(json, 'category'),
    type: strOrNull(json, 'type'),
  );

  final LotRef lot;
  final int capacity;
  final int occupied;
  final String? category;

  /// Null for the lot as a whole.
  final String? type;
}

// ----- Parking (D-065) -----

/// The trip a vehicle is out on: who sent it out, from where, since when.
class ParkingTrip {
  const ParkingTrip({
    required this.id,
    required this.startedBy,
    required this.originLot,
    required this.startedAtUtc,
    this.isOverdue = false,
  });

  factory ParkingTrip.fromJson(Json json) => ParkingTrip(
    id: integer(json, 'id'),
    startedBy: str(json, 'startedBy'),
    originLot: str(json, 'originLot'),
    startedAtUtc: utc(json, 'startedAtUtc'),
    isOverdue: boolean(json, 'isOverdue'),
  );

  final int id;
  final String startedBy;
  final String originLot;
  final DateTime startedAtUtc;
  final bool isOverdue;
}

class ParkingVehicle {
  const ParkingVehicle({
    required this.id,
    required this.registrationNumber,
    required this.category,
    required this.type,
    required this.status,
    this.trip,
  });

  factory ParkingVehicle.fromJson(Json json) => ParkingVehicle(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    category: str(json, 'category'),
    type: str(json, 'type'),
    status: enumOf(VehicleStatus.values, json['status'], VehicleStatus.inactive),
    trip: json['trip'] == null ? null : ParkingTrip.fromJson(asJson(json['trip'])),
  );

  final int id;
  final String registrationNumber;
  final String category;
  final String type;
  final VehicleStatus status;

  /// Set for a vehicle out on a trip.
  final ParkingTrip? trip;
}

/// A lot with its occupancy and the vehicles parked there.
class ParkingLotView {
  const ParkingLotView({
    required this.lot,
    required this.isActive,
    required this.total,
    required this.byType,
    required this.vehicles,
  });

  factory ParkingLotView.fromJson(Json json) => ParkingLotView(
    lot: LotRef.fromJson(asJson(json['lot'])),
    isActive: json['isActive'] as bool? ?? true,
    total: LotTotals.fromJson(asJson(json['total'])),
    byType: asList(json['byType'], LotTypeOccupancy.fromJson),
    vehicles: asList(json['vehicles'], ParkingVehicle.fromJson),
  );

  final LotRef lot;
  final bool isActive;
  final LotTotals total;
  final List<LotTypeOccupancy> byType;
  final List<ParkingVehicle> vehicles;
}

/// Live parking (D-065): every active lot with its vehicles, vehicles out on a trip, and vehicles not at a lot.
class Parking {
  const Parking({required this.lots, required this.onTrip, required this.notAtLot});

  factory Parking.fromJson(Json json) => Parking(
    lots: asList(json['lots'], ParkingLotView.fromJson),
    onTrip: asList(json['onTrip'], ParkingVehicle.fromJson),
    notAtLot: asList(json['notAtLot'], ParkingVehicle.fromJson),
  );

  final List<ParkingLotView> lots;
  final List<ParkingVehicle> onTrip;
  final List<ParkingVehicle> notAtLot;
}

class NeedsAttention {
  const NeedsAttention({
    required this.overdueTrips,
    required this.overdueTripList,
    required this.vehiclesNotAtLot,
    required this.vehiclesNotAtLotList,
    required this.lotsOverCapacity,
    required this.guardsWithoutLot,
    required this.guardsWithoutLotList,
  });

  factory NeedsAttention.fromJson(Json json) => NeedsAttention(
    overdueTrips: integer(json, 'overdueTrips'),
    overdueTripList: asList(json['overdueTripList'], TripSummary.fromJson),
    vehiclesNotAtLot: integer(json, 'vehiclesNotAtLot'),
    vehiclesNotAtLotList: asList(json['vehiclesNotAtLotList'], VehicleRef.fromJson),
    lotsOverCapacity: asList(json['lotsOverCapacity'], LotAttention.fromJson),
    guardsWithoutLot: integer(json, 'guardsWithoutLot'),
    guardsWithoutLotList: asList(json['guardsWithoutLotList'], PersonRef.fromJson),
  );

  final int overdueTrips;
  final List<TripSummary> overdueTripList;
  final int vehiclesNotAtLot;
  final List<VehicleRef> vehiclesNotAtLotList;
  final List<LotAttention> lotsOverCapacity;

  /// Active guards whose lot isn't set: they can't scan until an admin sets it (D-072).
  final int guardsWithoutLot;
  final List<PersonRef> guardsWithoutLotList;

  bool get isEmpty => overdueTrips == 0 && vehiclesNotAtLot == 0 && lotsOverCapacity.isEmpty && guardsWithoutLot == 0;
}

/// `GET dashboard` (A-01, RPT-01): today's figures (GST day) and what needs attention.
class Dashboard {
  const Dashboard({
    required this.onTripNow,
    required this.tripsToday,
    required this.secondsOutToday,
    required this.freeSpaces,
    required this.tripsPerHourToday,
    required this.needsAttention,
    this.lotFill = const [],
  });

  factory Dashboard.fromJson(Json json) => Dashboard(
    onTripNow: integer(json, 'onTripNow'),
    tripsToday: integer(json, 'tripsToday'),
    secondsOutToday: integer(json, 'secondsOutToday'),
    freeSpaces: integer(json, 'freeSpaces'),
    tripsPerHourToday: asList(json['tripsPerHourToday'], HourCount.fromJson),
    needsAttention: NeedsAttention.fromJson(asJson(json['needsAttention'])),
    lotFill: asList(json['lotFill'], LotFill.fromJson),
  );

  final int onTripNow;
  final int tripsToday;
  final int secondsOutToday;
  final int freeSpaces;
  final List<HourCount> tripsPerHourToday;
  final NeedsAttention needsAttention;

  /// Active lots, fullest first (D-070).
  final List<LotFill> lotFill;
}

/// Spaces taken at one lot now, shown as counts (D-085). [occupied] can be above [capacity]; [capacity] is 0 when no
/// spaces are set.
class LotFill {
  const LotFill({required this.lotId, required this.name, required this.occupied, required this.capacity});

  factory LotFill.fromJson(Json json) => LotFill(
    lotId: integer(json, 'lotId'),
    name: str(json, 'name'),
    occupied: integer(json, 'occupied'),
    capacity: integer(json, 'capacity'),
  );

  final int lotId;
  final String name;
  final int occupied;
  final int capacity;

  bool get isOverCapacity => capacity > 0 && occupied > capacity;
}

/// Seconds on one GST day (`date` is `yyyy-MM-dd`).
class DaySeconds {
  const DaySeconds({required this.date, required this.seconds});

  factory DaySeconds.fromJson(Json json) => DaySeconds(date: str(json, 'date'), seconds: integer(json, 'seconds'));

  final String date;
  final int seconds;
}

/// A vehicle's time out on trips in the range ([trips]: trips overlapping it), split by GST day.
class VehicleHoursRow {
  const VehicleHoursRow({required this.vehicle, required this.trips, required this.totalSeconds, required this.days});

  factory VehicleHoursRow.fromJson(Json json) => VehicleHoursRow(
    vehicle: VehicleRef.fromJson(asJson(json['vehicle'])),
    trips: integer(json, 'trips'),
    totalSeconds: integer(json, 'totalSeconds'),
    days: asList(json['days'], DaySeconds.fromJson),
  );

  final VehicleRef vehicle;
  final int trips;
  final int totalSeconds;
  final List<DaySeconds> days;
}

/// R-1 vehicle hours.
class VehicleHoursReport {
  const VehicleHoursReport({required this.totalSeconds, required this.vehicles, required this.rows});

  factory VehicleHoursReport.fromJson(Json json) => VehicleHoursReport(
    totalSeconds: integer(json, 'totalSeconds'),
    vehicles: integer(json, 'vehicles'),
    rows: asList(json['rows'], VehicleHoursRow.fromJson),
  );

  final int totalSeconds;
  final int vehicles;
  final List<VehicleHoursRow> rows;
}

class LotUtilizationRow {
  const LotUtilizationRow({
    required this.lot,
    required this.isActive,
    required this.total,
    required this.byType,
    required this.tripsStarted,
    required this.tripsReturned,
  });

  factory LotUtilizationRow.fromJson(Json json) => LotUtilizationRow(
    lot: LotRef.fromJson(asJson(json['lot'])),
    isActive: json['isActive'] as bool? ?? true,
    total: LotTotals.fromJson(asJson(json['total'])),
    byType: asList(json['byType'], LotTypeOccupancy.fromJson),
    tripsStarted: integer(json, 'tripsStarted'),
    tripsReturned: integer(json, 'tripsReturned'),
  );

  final LotRef lot;
  final bool isActive;
  final LotTotals total;
  final List<LotTypeOccupancy> byType;
  final int tripsStarted;
  final int tripsReturned;
}

/// R-3 lot utilisation: current occupancy plus movements in the period.
class LotUtilizationReport {
  const LotUtilizationReport({required this.from, required this.to, required this.rows});

  factory LotUtilizationReport.fromJson(Json json) => LotUtilizationReport(
    from: str(json, 'from'),
    to: str(json, 'to'),
    rows: asList(json['rows'], LotUtilizationRow.fromJson),
  );

  final String from;
  final String to;
  final List<LotUtilizationRow> rows;
}
