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

  /// Null when the vehicle is out (trip or transfer) or "Not at a lot".
  final LotRef? currentLot;

  /// Left somewhere other than a lot; an admin places it at a lot (VEH-05).
  final bool isNotAtLot;
  final String qrToken;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;
  final String rowVersion;

  VehicleRef get ref => VehicleRef(id: id, registrationNumber: registrationNumber, category: category, type: type);
}

/// One line of `GET vehicles/{id}/history`. Kind: Trip, Transfer, or an admin action
/// (Create, Update, StatusChange, LocationResolve).
class VehicleHistoryEntry {
  const VehicleHistoryEntry({
    required this.atUtc,
    required this.kind,
    required this.description,
    this.endedAtUtc,
    this.durationSeconds,
    this.tripId,
    this.transferId,
  });

  factory VehicleHistoryEntry.fromJson(Json json) => VehicleHistoryEntry(
    atUtc: utc(json, 'atUtc'),
    endedAtUtc: utcOrNull(json, 'endedAtUtc'),
    kind: str(json, 'kind'),
    description: str(json, 'description'),
    durationSeconds: intOrNull(json, 'durationSeconds'),
    tripId: intOrNull(json, 'tripId'),
    transferId: intOrNull(json, 'transferId'),
  );

  final DateTime atUtc;
  final DateTime? endedAtUtc;
  final String kind;
  final String description;
  final int? durationSeconds;
  final int? tripId;
  final int? transferId;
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

/// A staff account (driver), `GET staff/{id}`.
class StaffMember {
  const StaffMember({
    required this.id,
    required this.loginId,
    required this.fullName,
    required this.mobile,
    required this.licenceNumber,
    required this.isActive,
    required this.rowVersion,
    this.isBusy = false,
    this.email,
    this.photoUrl,
    this.createdAtUtc,
  });

  factory StaffMember.fromJson(Json json) => StaffMember(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    fullName: str(json, 'fullName'),
    mobile: str(json, 'mobile'),
    email: strOrNull(json, 'email'),
    licenceNumber: str(json, 'licenceNumber'),
    photoUrl: strOrNull(json, 'photoUrl'),
    isActive: boolean(json, 'isActive'),
    isBusy: boolean(json, 'isBusy'),
    createdAtUtc: utcOrNull(json, 'createdAtUtc'),
    rowVersion: str(json, 'rowVersion'),
  );

  final int id;
  final String loginId;
  final String fullName;
  final String mobile;
  final String? email;
  final String licenceNumber;
  final String? photoUrl;
  final bool isActive;

  /// On a trip or driving a transfer right now (D-026).
  final bool isBusy;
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

/// `GET staff/{id}/trips`: the trips a staff member took part in and their hours in the range (STF-03).
class StaffTrips {
  const StaffTrips({required this.staff, required this.totalSeconds, required this.trips});

  factory StaffTrips.fromJson(Json json) => StaffTrips(
    staff: StaffRef.fromJson(asJson(json['staff'])),
    totalSeconds: integer(json, 'totalSeconds'),
    trips: PagedResult.fromJson(asJson(json['trips']), TripSummary.fromJson),
  );

  final StaffRef staff;
  final int totalSeconds;
  final PagedResult<TripSummary> trips;
}

/// `GET settings` (SET-01).
class AppSettings {
  const AppSettings({
    required this.staffIdPrefix,
    required this.reminderRepeatMinutes,
    required this.rowVersion,
    this.minStaffAppVersion,
    this.minAdminAppVersion,
  });

  factory AppSettings.fromJson(Json json) => AppSettings(
    staffIdPrefix: str(json, 'staffIdPrefix'),
    reminderRepeatMinutes: integer(json, 'reminderRepeatMinutes'),
    minStaffAppVersion: strOrNull(json, 'minStaffAppVersion'),
    minAdminAppVersion: strOrNull(json, 'minAdminAppVersion'),
    rowVersion: str(json, 'rowVersion'),
  );

  final String staffIdPrefix;

  /// Minutes between reminders once a trip or transfer is overdue (from the end of the day it started, D-069).
  final int reminderRepeatMinutes;

  /// Oldest DM Staff / DM Admin version allowed (D-058); null = no minimum.
  final String? minStaffAppVersion;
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
  const AppVersions({required this.staff, required this.staffNotSeen, required this.admin, required this.adminNotSeen});

  factory AppVersions.fromJson(Json json) => AppVersions(
    staff: (json['staff'] as List? ?? const []).map((e) => VersionUsage.fromJson(asJson(e))).toList(),
    staffNotSeen: integer(json, 'staffNotSeen'),
    admin: (json['admin'] as List? ?? const []).map((e) => VersionUsage.fromJson(asJson(e))).toList(),
    adminNotSeen: integer(json, 'adminNotSeen'),
  );

  final List<VersionUsage> staff;
  final int staffNotSeen;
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
    user: StaffRef.fromJson(asJson(json['user'])),
    action: str(json, 'action'),
    entityType: str(json, 'entityType'),
    entityId: integer(json, 'entityId'),
    before: json['before'] is Map<String, Object?> ? json['before']! as Json : null,
    after: json['after'] is Map<String, Object?> ? json['after']! as Json : null,
  );

  final int id;
  final DateTime atUtc;
  final StaffRef user;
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

enum ParkingActivityKind { trip, transferWaiting, transferOnTheWay }

/// What a vehicle is doing now: out on a trip, or in a transfer (waiting to depart or on the way).
class ParkingActivity {
  const ParkingActivity({
    required this.kind,
    required this.id,
    required this.place,
    required this.sinceUtc,
    this.driver,
    this.isOverdue = false,
  });

  factory ParkingActivity.fromJson(Json json) => ParkingActivity(
    kind: enumOf(ParkingActivityKind.values, json['kind'], ParkingActivityKind.trip),
    id: integer(json, 'id'),
    driver: strOrNull(json, 'driver'),
    place: str(json, 'place'),
    sinceUtc: utc(json, 'sinceUtc'),
    isOverdue: json['isOverdue'] as bool? ?? false,
  );

  final ParkingActivityKind kind;

  /// The trip or transfer.
  final int id;
  final String? driver;

  /// A trip's destination, or the lot a transfer goes to.
  final String place;
  final DateTime sinceUtc;
  final bool isOverdue;

  bool get isTrip => kind == ParkingActivityKind.trip;
}

class ParkingVehicle {
  const ParkingVehicle({
    required this.id,
    required this.registrationNumber,
    required this.category,
    required this.type,
    required this.status,
    this.activity,
  });

  factory ParkingVehicle.fromJson(Json json) => ParkingVehicle(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    category: str(json, 'category'),
    type: str(json, 'type'),
    status: enumOf(VehicleStatus.values, json['status'], VehicleStatus.inactive),
    activity: json['activity'] == null ? null : ParkingActivity.fromJson(asJson(json['activity'])),
  );

  final int id;
  final String registrationNumber;
  final String category;
  final String type;
  final VehicleStatus status;
  final ParkingActivity? activity;
}

/// A lot with its occupancy and the vehicles counted there (a vehicle leaving by transfer counts until it arrives).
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

  /// Vehicles in a transfer (waiting to depart or on the way); they still count at their lot.
  int get inTransfer =>
      lots.fold(0, (sum, lot) => sum + lot.vehicles.where((v) => v.activity != null && !v.activity!.isTrip).length);
}

class NeedsAttention {
  const NeedsAttention({
    required this.overdueTrips,
    required this.overdueTripList,
    required this.overdueTransfers,
    required this.vehiclesNotAtLot,
    required this.vehiclesNotAtLotList,
    required this.lotsOverCapacity,
    required this.transfersWaiting,
    required this.transfersWaitingList,
    this.openRequests = 0,
    this.openRequestList = const [],
  });

  factory NeedsAttention.fromJson(Json json) => NeedsAttention(
    overdueTrips: integer(json, 'overdueTrips'),
    overdueTripList: asList(json['overdueTripList'], TripSummary.fromJson),
    overdueTransfers: integer(json, 'overdueTransfers'),
    vehiclesNotAtLot: integer(json, 'vehiclesNotAtLot'),
    vehiclesNotAtLotList: asList(json['vehiclesNotAtLotList'], VehicleRef.fromJson),
    lotsOverCapacity: asList(json['lotsOverCapacity'], LotAttention.fromJson),
    transfersWaiting: integer(json, 'transfersWaiting'),
    transfersWaitingList: asList(json['transfersWaitingList'], Transfer.fromJson),
    openRequests: integer(json, 'openRequests'),
    openRequestList: asList(json['openRequestList'], TripRequestInfo.fromJson),
  );

  final int overdueTrips;
  final List<TripSummary> overdueTripList;
  final int overdueTransfers;
  final int vehiclesNotAtLot;
  final List<VehicleRef> vehiclesNotAtLotList;
  final List<LotAttention> lotsOverCapacity;
  final int transfersWaiting;
  final List<Transfer> transfersWaitingList;

  /// Drivers' emergency requests waiting for an admin, oldest first (D-064).
  final int openRequests;
  final List<TripRequestInfo> openRequestList;

  bool get isEmpty =>
      openRequests == 0 &&
      overdueTrips == 0 &&
      overdueTransfers == 0 &&
      vehiclesNotAtLot == 0 &&
      lotsOverCapacity.isEmpty &&
      transfersWaiting == 0;
}

/// `GET dashboard` (A-01, RPT-01): today's figures (GST day) and what needs attention.
class Dashboard {
  const Dashboard({
    required this.onTripNow,
    required this.transfersInTransit,
    required this.tripsToday,
    required this.secondsOutToday,
    required this.freeSpaces,
    required this.tripsPerHourToday,
    required this.needsAttention,
    this.lotFill = const [],
  });

  factory Dashboard.fromJson(Json json) => Dashboard(
    onTripNow: integer(json, 'onTripNow'),
    transfersInTransit: integer(json, 'transfersInTransit'),
    tripsToday: integer(json, 'tripsToday'),
    secondsOutToday: integer(json, 'secondsOutToday'),
    freeSpaces: integer(json, 'freeSpaces'),
    tripsPerHourToday: asList(json['tripsPerHourToday'], HourCount.fromJson),
    needsAttention: NeedsAttention.fromJson(asJson(json['needsAttention'])),
    lotFill: asList(json['lotFill'], LotFill.fromJson),
  );

  final int onTripNow;
  final int transfersInTransit;
  final int tripsToday;
  final int secondsOutToday;
  final int freeSpaces;
  final List<HourCount> tripsPerHourToday;
  final NeedsAttention needsAttention;

  /// Active lots, fullest first (D-070). Empty from an API before 1.1.2.
  final List<LotFill> lotFill;
}

/// How full one lot is now (D-070). [occupied] can be above [capacity]; [capacity] is 0 when no spaces are set.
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

  /// Occupied ÷ capacity (above 1 when over capacity); null when the lot has no spaces set.
  double? get ratio => capacity <= 0 ? null : occupied / capacity;

  bool get isOverCapacity => capacity > 0 && occupied > capacity;
}

/// Seconds on one GST day (`date` is `yyyy-MM-dd`).
class DaySeconds {
  const DaySeconds({required this.date, required this.seconds});

  factory DaySeconds.fromJson(Json json) => DaySeconds(date: str(json, 'date'), seconds: integer(json, 'seconds'));

  final String date;
  final int seconds;
}

class VehicleHoursRow {
  const VehicleHoursRow({
    required this.vehicle,
    required this.tripSeconds,
    required this.transferSeconds,
    required this.totalSeconds,
    required this.days,
  });

  factory VehicleHoursRow.fromJson(Json json) => VehicleHoursRow(
    vehicle: VehicleRef.fromJson(asJson(json['vehicle'])),
    tripSeconds: integer(json, 'tripSeconds'),
    transferSeconds: integer(json, 'transferSeconds'),
    totalSeconds: integer(json, 'totalSeconds'),
    days: asList(json['days'], DaySeconds.fromJson),
  );

  final VehicleRef vehicle;
  final int tripSeconds;
  final int transferSeconds;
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

class StaffHoursRow {
  const StaffHoursRow({
    required this.staff,
    required this.trips,
    required this.transfers,
    required this.tripSeconds,
    required this.transferSeconds,
    required this.totalSeconds,
    required this.days,
  });

  factory StaffHoursRow.fromJson(Json json) => StaffHoursRow(
    staff: StaffRef.fromJson(asJson(json['staff'])),
    trips: integer(json, 'trips'),
    transfers: integer(json, 'transfers'),
    tripSeconds: integer(json, 'tripSeconds'),
    transferSeconds: integer(json, 'transferSeconds'),
    totalSeconds: integer(json, 'totalSeconds'),
    days: asList(json['days'], DaySeconds.fromJson),
  );

  final StaffRef staff;
  final int trips;
  final int transfers;
  final int tripSeconds;
  final int transferSeconds;
  final int totalSeconds;
  final List<DaySeconds> days;
}

/// R-2 staff (driver) hours.
class StaffHoursReport {
  const StaffHoursReport({required this.totalSeconds, required this.staff, required this.rows});

  factory StaffHoursReport.fromJson(Json json) => StaffHoursReport(
    totalSeconds: integer(json, 'totalSeconds'),
    staff: integer(json, 'staff'),
    rows: asList(json['rows'], StaffHoursRow.fromJson),
  );

  final int totalSeconds;
  final int staff;
  final List<StaffHoursRow> rows;
}

class LotUtilizationRow {
  const LotUtilizationRow({
    required this.lot,
    required this.isActive,
    required this.total,
    required this.byType,
    required this.tripsStarted,
    required this.tripsReturned,
    required this.transfersOut,
    required this.transfersIn,
  });

  factory LotUtilizationRow.fromJson(Json json) => LotUtilizationRow(
    lot: LotRef.fromJson(asJson(json['lot'])),
    isActive: json['isActive'] as bool? ?? true,
    total: LotTotals.fromJson(asJson(json['total'])),
    byType: asList(json['byType'], LotTypeOccupancy.fromJson),
    tripsStarted: integer(json, 'tripsStarted'),
    tripsReturned: integer(json, 'tripsReturned'),
    transfersOut: integer(json, 'transfersOut'),
    transfersIn: integer(json, 'transfersIn'),
  );

  final LotRef lot;
  final bool isActive;
  final LotTotals total;
  final List<LotTypeOccupancy> byType;
  final int tripsStarted;
  final int tripsReturned;
  final int transfersOut;
  final int transfersIn;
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
