import 'json.dart';

// Shapes follow API_DOCUMENTATION.md v2.0 (field names are the API's camelCase names).

enum UserRole { admin, guard }

enum VehicleStatus { available, active, inactive, underMaintenance }

/// A trip is open until a guard scans the vehicle In, or an admin ends it (D-063, D-073).
enum TripStatus { active, ended }

enum LotType { open, underground, other }

/// Overdue reminders go to admins; a guard hears when an admin ends a trip they started (D-072).
enum NotificationType { tripOverdue, tripEndedByAdmin, unknown }

/// What a scan does: send a parked vehicle Out, or bring a vehicle on a trip In (D-073).
enum ScanDirection { goingOut, comingIn }

/// The API's enum names are PascalCase; Dart's are camelCase.
String apiName(Enum value) => value.name[0].toUpperCase() + value.name.substring(1);

/// Non-blocking warning or block reason: `{ code, message }`.
class Notice {
  const Notice({required this.code, required this.message});

  factory Notice.fromJson(Json json) => Notice(code: str(json, 'code'), message: str(json, 'message'));

  static Notice? maybe(Object? json) => json == null ? null : Notice.fromJson(asJson(json));

  final String code;
  final String message;
}

class LotRef {
  const LotRef({required this.id, required this.code, required this.name});

  factory LotRef.fromJson(Json json) => LotRef(id: integer(json, 'id'), code: str(json, 'code'), name: str(json, 'name'));

  static LotRef? maybe(Object? json) => json == null ? null : LotRef.fromJson(asJson(json));

  final int id;
  final String code;
  final String name;
}

/// A guard or admin as shown on a trip, a notification or the audit log.
class PersonRef {
  const PersonRef({required this.id, required this.loginId, required this.fullName, this.photoUrl});

  factory PersonRef.fromJson(Json json) => PersonRef(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    fullName: str(json, 'fullName'),
    photoUrl: strOrNull(json, 'photoUrl'),
  );

  static PersonRef? maybe(Object? json) => json == null ? null : PersonRef.fromJson(asJson(json));

  final int id;
  final String loginId;
  final String fullName;
  final String? photoUrl;
}

/// `GET auth/me` and the sign-in response.
class Me {
  const Me({
    required this.id,
    required this.loginId,
    required this.role,
    required this.fullName,
    required this.mobile,
    this.email,
    this.photoUrl,
    this.lot,
  });

  factory Me.fromJson(Json json) => Me(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    role: enumOf(UserRole.values, json['role'], UserRole.guard),
    fullName: str(json, 'fullName'),
    mobile: str(json, 'mobile'),
    email: strOrNull(json, 'email'),
    photoUrl: strOrNull(json, 'photoUrl'),
    lot: LotRef.maybe(json['lot']),
  );

  final int id;
  final String loginId;
  final UserRole role;
  final String fullName;
  final String mobile;
  final String? email;
  final String? photoUrl;

  /// The lot a guard works at, set by an admin (D-072); null for admins and for a guard whose lot isn't set yet.
  final LotRef? lot;

  String get firstName => fullName.split(' ').first;
}

/// Activity in a period (`GET auth/me/profile`, `guards/{id}/profile`, `admins/{id}/profile`): trips the person
/// started (scanned Out; guards only) and trips they ended (a guard's In scans; an admin's forgotten trips, D-063).
class ProfileStats {
  const ProfileStats({required this.started, required this.ended});

  factory ProfileStats.fromJson(Json json) =>
      ProfileStats(started: integer(json, 'started'), ended: integer(json, 'ended'));

  final int started;
  final int ended;
}

/// Failed sign-ins since the last good one, and when a current lock-out ends. Only on someone else's profile.
class AccountLockout {
  const AccountLockout({required this.failedSignIns, this.lockedUntilUtc});

  factory AccountLockout.fromJson(Json json) =>
      AccountLockout(failedSignIns: integer(json, 'failedSignIns'), lockedUntilUtc: utcOrNull(json, 'lockedUntilUtc'));

  final int failedSignIns;
  final DateTime? lockedUntilUtc;
}

/// A person's profile: account, last use of their app, activity this month and all time, latest trips.
class Profile {
  const Profile({
    required this.id,
    required this.loginId,
    required this.role,
    required this.fullName,
    required this.mobile,
    required this.isActive,
    required this.memberSinceUtc,
    required this.thisMonth,
    required this.allTime,
    this.email,
    this.photoUrl,
    this.lot,
    this.lastSeenAtUtc,
    this.appVersion,
    this.lockout,
    this.recentTrips = const [],
  });

  factory Profile.fromJson(Json json) => Profile(
    id: integer(json, 'id'),
    loginId: str(json, 'loginId'),
    role: enumOf(UserRole.values, json['role'], UserRole.guard),
    fullName: str(json, 'fullName'),
    mobile: str(json, 'mobile'),
    email: strOrNull(json, 'email'),
    photoUrl: strOrNull(json, 'photoUrl'),
    lot: LotRef.maybe(json['lot']),
    isActive: boolean(json, 'isActive'),
    memberSinceUtc: utc(json, 'memberSinceUtc'),
    lastSeenAtUtc: utcOrNull(json, 'lastSeenAtUtc'),
    appVersion: strOrNull(json, 'appVersion'),
    lockout: json['lockout'] == null ? null : AccountLockout.fromJson(asJson(json['lockout'])),
    thisMonth: ProfileStats.fromJson(asJson(json['thisMonth'])),
    allTime: ProfileStats.fromJson(asJson(json['allTime'])),
    recentTrips: asList(json['recentTrips'], TripSummary.fromJson),
  );

  final int id;
  final String loginId;
  final UserRole role;
  final String fullName;
  final String mobile;
  final String? email;
  final String? photoUrl;

  /// A guard's lot (D-072).
  final LotRef? lot;
  final bool isActive;
  final DateTime memberSinceUtc;

  /// The last request from their app (at most 5 minutes stale) and its version.
  final DateTime? lastSeenAtUtc;
  final String? appVersion;
  final AccountLockout? lockout;
  final ProfileStats thisMonth;
  final ProfileStats allTime;

  /// Trips the person started or ended, latest first.
  final List<TripSummary> recentTrips;

  bool get isGuard => role == UserRole.guard;
}

class VehicleRef {
  const VehicleRef({required this.id, required this.registrationNumber, required this.category, required this.type});

  factory VehicleRef.fromJson(Json json) => VehicleRef(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    category: str(json, 'category'),
    type: str(json, 'type'),
  );

  final int id;
  final String registrationNumber;
  final String category;
  final String type;
}

class VehicleCard extends VehicleRef {
  const VehicleCard({
    required super.id,
    required super.registrationNumber,
    required super.category,
    required super.type,
    required this.brand,
    required this.model,
    required this.colour,
    required this.status,
    this.photoUrl,
    this.currentLot,
  });

  factory VehicleCard.fromJson(Json json) => VehicleCard(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    category: str(json, 'category'),
    type: str(json, 'type'),
    brand: str(json, 'brand'),
    model: str(json, 'model'),
    colour: str(json, 'colour'),
    photoUrl: strOrNull(json, 'photoUrl'),
    status: enumOf(VehicleStatus.values, json['status'], VehicleStatus.inactive),
    currentLot: LotRef.maybe(json['currentLot']),
  );

  final String brand;
  final String model;
  final String colour;
  final String? photoUrl;
  final VehicleStatus status;

  /// Null when the vehicle is not at a lot or is out on a trip.
  final LotRef? currentLot;
}

/// `GET vehicles/lookup` (G-02, G-04): the scanned vehicle and what the guard can do with it now.
class VehicleLookup {
  const VehicleLookup({
    required this.vehicle,
    required this.direction,
    required this.yourLot,
    this.blockReason,
    this.movesToYourLot = false,
    this.openTrip,
    this.space,
  });

  factory VehicleLookup.fromJson(Json json) => VehicleLookup(
    vehicle: VehicleCard.fromJson(asJson(json['vehicle'])),
    direction: json['direction'] == 'In' ? ScanDirection.comingIn : ScanDirection.goingOut,
    blockReason: Notice.maybe(json['blockReason']),
    movesToYourLot: boolean(json, 'movesToYourLot'),
    openTrip: json['openTrip'] == null ? null : TripSummary.fromJson(asJson(json['openTrip'])),
    yourLot: LotRef.fromJson(asJson(json['yourLot'])),
    space: json['space'] == null ? null : LotTypeOccupancy.fromJson(asJson(json['space'])),
  );

  final VehicleCard vehicle;
  final ScanDirection direction;

  /// Why it can't go out (inactive or under maintenance); null when it can.
  final Notice? blockReason;

  /// Going out from another lot or from "Not at a lot": starting moves it to [yourLot] first (logged).
  final bool movesToYourLot;

  /// The trip it is out on; set when [direction] is In.
  final TripSummary? openTrip;
  final LotRef yourLot;

  /// Spaces for this vehicle's type at [yourLot]; null when the lot sets no capacity for it.
  final LotTypeOccupancy? space;

  bool get isComingIn => direction == ScanDirection.comingIn;

  bool get canStart => !isComingIn && blockReason == null;
}

class ReminderEntry {
  const ReminderEntry({required this.number, required this.sentAtUtc});

  factory ReminderEntry.fromJson(Json json) =>
      ReminderEntry(number: integer(json, 'number'), sentAtUtc: utc(json, 'sentAtUtc'));

  final int number;
  final DateTime sentAtUtc;
}

/// `GET trips/{id}` and the result of start, end and admin end.
class TripDetail {
  const TripDetail({
    required this.id,
    required this.status,
    required this.startedAtUtc,
    required this.originLot,
    required this.startedBy,
    required this.vehicle,
    this.endedAtUtc,
    this.totalSeconds,
    this.isOverdue = false,
    this.nextReminderAtUtc,
    this.movedToOrigin = false,
    this.movedFromLot,
    this.signatureUrl,
    this.returnLot,
    this.endedBy,
    this.endedByAdmin = false,
    this.endNote,
    this.warnings = const [],
    this.reminders = const [],
  });

  factory TripDetail.fromJson(Json json) => TripDetail(
    id: integer(json, 'id'),
    status: enumOf(TripStatus.values, json['status'], TripStatus.ended),
    startedAtUtc: utc(json, 'startedAtUtc'),
    endedAtUtc: utcOrNull(json, 'endedAtUtc'),
    totalSeconds: intOrNull(json, 'totalSeconds'),
    isOverdue: boolean(json, 'isOverdue'),
    nextReminderAtUtc: utcOrNull(json, 'nextReminderAtUtc'),
    originLot: LotRef.fromJson(asJson(json['originLot'])),
    movedToOrigin: boolean(json, 'movedToOrigin'),
    movedFromLot: LotRef.maybe(json['movedFromLot']),
    startedBy: PersonRef.fromJson(asJson(json['startedBy'])),
    vehicle: VehicleCard.fromJson(asJson(json['vehicle'])),
    signatureUrl: strOrNull(json, 'signatureUrl'),
    returnLot: LotRef.maybe(json['returnLot']),
    endedBy: PersonRef.maybe(json['endedBy']),
    endedByAdmin: boolean(json, 'endedByAdmin'),
    endNote: strOrNull(json, 'endNote'),
    warnings: asList(json['warnings'], Notice.fromJson),
    reminders: asList(json['reminders'], ReminderEntry.fromJson),
  );

  final int id;
  final TripStatus status;
  final DateTime startedAtUtc;
  final DateTime? endedAtUtc;
  final int? totalSeconds;
  final bool isOverdue;
  final DateTime? nextReminderAtUtc;

  /// The lot it went out from: the starting guard's lot.
  final LotRef originLot;

  /// It was recorded somewhere else and was moved to [originLot] before going out; [movedFromLot] is null when it
  /// was "Not at a lot".
  final bool movedToOrigin;
  final LotRef? movedFromLot;
  final PersonRef startedBy;
  final VehicleCard vehicle;
  final String? signatureUrl;

  /// Where it came back to; null while out, or when an admin left it "Not at a lot".
  final LotRef? returnLot;

  /// The guard who scanned it In, or the admin who ended it (D-063).
  final PersonRef? endedBy;
  final bool endedByAdmin;

  /// The admin's reason for ending it (D-063).
  final String? endNote;
  final List<Notice> warnings;

  /// Reminders sent so far; filled for admins (A-04).
  final List<ReminderEntry> reminders;

  bool get isActive => status == TripStatus.active;
}

class TripSummary {
  const TripSummary({
    required this.id,
    required this.status,
    required this.startedAtUtc,
    required this.originLot,
    required this.startedBy,
    required this.vehicle,
    this.endedAtUtc,
    this.totalSeconds,
    this.isOverdue = false,
    this.returnLot,
    this.endedBy,
    this.endedByAdmin = false,
  });

  factory TripSummary.fromJson(Json json) => TripSummary(
    id: integer(json, 'id'),
    status: enumOf(TripStatus.values, json['status'], TripStatus.ended),
    startedAtUtc: utc(json, 'startedAtUtc'),
    endedAtUtc: utcOrNull(json, 'endedAtUtc'),
    totalSeconds: intOrNull(json, 'totalSeconds'),
    isOverdue: boolean(json, 'isOverdue'),
    originLot: LotRef.fromJson(asJson(json['originLot'])),
    returnLot: LotRef.maybe(json['returnLot']),
    startedBy: PersonRef.fromJson(asJson(json['startedBy'])),
    endedBy: PersonRef.maybe(json['endedBy']),
    endedByAdmin: boolean(json, 'endedByAdmin'),
    vehicle: VehicleRef.fromJson(asJson(json['vehicle'])),
  );

  final int id;
  final TripStatus status;
  final DateTime startedAtUtc;
  final DateTime? endedAtUtc;
  final int? totalSeconds;
  final bool isOverdue;
  final LotRef originLot;
  final LotRef? returnLot;
  final PersonRef startedBy;
  final PersonRef? endedBy;

  /// Ended by an admin, not scanned In (D-063).
  final bool endedByAdmin;
  final VehicleRef vehicle;

  bool get isActive => status == TripStatus.active;
}

/// `GET trips/mine`: open trips the guard started (overdue first) and those that ended today (G-05, GST), and the
/// guard's last Outs and Ins, newest first (Home, D-076).
class GuardTrips {
  const GuardTrips({required this.open, required this.endedToday, required this.recent});

  factory GuardTrips.fromJson(Json json) => GuardTrips(
    open: asList(json['open'], TripSummary.fromJson),
    endedToday: asList(json['endedToday'], TripSummary.fromJson),
    recent: asList(json['recent'], GuardActionEntry.fromJson),
  );

  final List<TripSummary> open;
  final List<TripSummary> endedToday;
  final List<GuardActionEntry> recent;
}

/// One Out (the guard started the trip) or In (the guard ended it).
class GuardActionEntry {
  const GuardActionEntry({required this.isOut, required this.atUtc, required this.trip});

  factory GuardActionEntry.fromJson(Json json) => GuardActionEntry(
    isOut: json['action'] == 'Out',
    atUtc: utc(json, 'atUtc'),
    trip: TripSummary.fromJson(asJson(json['trip'])),
  );

  final bool isOut;
  final DateTime atUtc;
  final TripSummary trip;
}

class PagedResult<T> {
  const PagedResult({required this.items, required this.page, required this.pageSize, required this.totalCount});

  factory PagedResult.fromJson(Json json, T Function(Json json) parse) => PagedResult(
    items: asList(json['items'], parse),
    page: integer(json, 'page'),
    pageSize: integer(json, 'pageSize'),
    totalCount: integer(json, 'totalCount'),
  );

  final List<T> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}

class LotTotals {
  const LotTotals({
    required this.capacity,
    required this.occupied,
    required this.available,
    required this.isFull,
    required this.isOverCapacity,
  });

  factory LotTotals.fromJson(Json json) => LotTotals(
    capacity: integer(json, 'capacity'),
    occupied: integer(json, 'occupied'),
    available: integer(json, 'available'),
    isFull: boolean(json, 'isFull'),
    isOverCapacity: boolean(json, 'isOverCapacity'),
  );

  final int capacity;
  final int occupied;

  /// Can be negative when the lot is over capacity.
  final int available;
  final bool isFull;
  final bool isOverCapacity;

  double get fill => capacity <= 0 ? 0 : (occupied / capacity).clamp(0, 1).toDouble();
}

/// `GET lots/{id}/vehicles` (D-077): a vehicle parked at the lot now.
class LotVehicle {
  const LotVehicle({
    required this.id,
    required this.registrationNumber,
    required this.vehicleTypeId,
    required this.category,
    required this.type,
    required this.brand,
    required this.model,
    required this.colour,
    required this.status,
  });

  factory LotVehicle.fromJson(Json json) => LotVehicle(
    id: integer(json, 'id'),
    registrationNumber: str(json, 'registrationNumber'),
    vehicleTypeId: integer(json, 'vehicleTypeId'),
    category: str(json, 'category'),
    type: str(json, 'type'),
    brand: str(json, 'brand'),
    model: str(json, 'model'),
    colour: str(json, 'colour'),
    status: enumOf(VehicleStatus.values, json['status'], VehicleStatus.available),
  );

  final int id;
  final String registrationNumber;
  final int vehicleTypeId;
  final String category;
  final String type;
  final String brand;
  final String model;
  final String colour;
  final VehicleStatus status;
}

class LotTypeOccupancy {
  const LotTypeOccupancy({
    required this.vehicleTypeId,
    required this.type,
    required this.category,
    required this.occupied,
    this.capacity,
    this.available,
    this.baselineOccupied = 0,
  });

  factory LotTypeOccupancy.fromJson(Json json) => LotTypeOccupancy(
    vehicleTypeId: integer(json, 'vehicleTypeId'),
    type: str(json, 'type'),
    category: str(json, 'category'),
    capacity: intOrNull(json, 'capacity'),
    baselineOccupied: integer(json, 'baselineOccupied'),
    occupied: integer(json, 'occupied'),
    available: intOrNull(json, 'available'),
  );

  final int vehicleTypeId;
  final String type;
  final String category;

  /// Null when the lot sets no capacity for this type.
  final int? capacity;

  /// Vehicles of this type counted as parked before the system went live (admin-set).
  final int baselineOccupied;
  final int occupied;
  final int? available;
}

class Lot {
  const Lot({
    required this.id,
    required this.code,
    required this.name,
    required this.address,
    required this.contactName,
    required this.contactNumber,
    required this.lotType,
    required this.total,
    required this.byType,
    this.opensAt,
    this.closesAt,
    this.isActive = true,
    this.baselineOccupied = 0,
    this.rowVersion = '',
  });

  factory Lot.fromJson(Json json) => Lot(
    id: integer(json, 'id'),
    code: str(json, 'code'),
    name: str(json, 'name'),
    address: str(json, 'address'),
    contactName: str(json, 'contactName'),
    contactNumber: str(json, 'contactNumber'),
    opensAt: strOrNull(json, 'opensAt'),
    closesAt: strOrNull(json, 'closesAt'),
    lotType: enumOf(LotType.values, json['lotType'], LotType.other),
    total: LotTotals.fromJson(asJson(json['total'])),
    byType: asList(json['byType'], LotTypeOccupancy.fromJson),
    isActive: json['isActive'] as bool? ?? true,
    baselineOccupied: integer(json, 'baselineOccupied'),
    rowVersion: str(json, 'rowVersion'),
  );

  final int id;
  final String code;
  final String name;
  final String address;
  final String contactName;
  final String contactNumber;
  final String? opensAt;
  final String? closesAt;
  final LotType lotType;
  final LotTotals total;
  final List<LotTypeOccupancy> byType;
  final bool isActive;
  final int baselineOccupied;

  /// Concurrency token for edits (admin).
  final String rowVersion;

  String get hours => opensAt == null || closesAt == null ? 'Open 24 hours' : '$opensAt – $closesAt';

  LotRef get ref => LotRef(id: id, code: code, name: name);
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAtUtc,
    this.targetType,
    this.targetId,
    this.readAtUtc,
  });

  factory AppNotification.fromJson(Json json) => AppNotification(
    id: integer(json, 'id'),
    type: enumOf(NotificationType.values, json['type'], NotificationType.unknown),
    title: str(json, 'title'),
    body: str(json, 'body'),
    targetType: strOrNull(json, 'targetType'),
    targetId: intOrNull(json, 'targetId'),
    createdAtUtc: utc(json, 'createdAtUtc'),
    readAtUtc: utcOrNull(json, 'readAtUtc'),
  );

  final int id;
  final NotificationType type;
  final String title;
  final String body;

  /// "Trip".
  final String? targetType;
  final int? targetId;
  final DateTime createdAtUtc;
  final DateTime? readAtUtc;

  bool get isRead => readAtUtc != null;
}

class NotificationPage extends PagedResult<AppNotification> {
  const NotificationPage({
    required super.items,
    required super.page,
    required super.pageSize,
    required super.totalCount,
    required this.unreadCount,
  });

  factory NotificationPage.fromJson(Json json) => NotificationPage(
    items: asList(json['items'], AppNotification.fromJson),
    page: integer(json, 'page'),
    pageSize: integer(json, 'pageSize'),
    totalCount: integer(json, 'totalCount'),
    unreadCount: integer(json, 'unreadCount'),
  );

  final int unreadCount;
}
