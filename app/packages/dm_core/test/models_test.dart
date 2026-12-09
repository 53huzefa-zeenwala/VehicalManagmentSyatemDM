import 'package:dm_core/dm_core.dart';
import 'package:flutter_test/flutter_test.dart';

// JSON shaped exactly as API_DOCUMENTATION.md v2.0 / the API's DTOs return it.
const _lotRef = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};
const _lotB = {'id': 2, 'code': 'TEST-B', 'name': 'Test Lot B'};
const _guard = {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Guard One', 'photoUrl': null};
const _vehicleRef = {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'};
const _vehicleCard = {
  ..._vehicleRef,
  'brand': 'Toyota',
  'model': 'Camry',
  'colour': 'White',
  'photoUrl': null,
  'status': 'Active',
  'currentLot': null,
};
const _openTrip = {
  'id': 42,
  'status': 'Active',
  'startedAtUtc': '2026-11-27T08:15:00.000Z',
  'endedAtUtc': null,
  'totalSeconds': null,
  'isOverdue': false,
  'originLot': _lotB,
  'returnLot': null,
  'startedBy': _guard,
  'endedBy': null,
  'endedByAdmin': false,
  'vehicle': _vehicleRef,
};

void main() {
  test('trip detail parses refs, the move to the origin lot, enums and UTC times', () {
    final trip = TripDetail.fromJson({
      'id': 42,
      'status': 'Active',
      'startedAtUtc': '2026-11-27T08:15:00.000Z',
      'endedAtUtc': null,
      'totalSeconds': null,
      'isOverdue': true,
      'nextReminderAtUtc': '2026-11-27T10:15:00.000Z',
      'originLot': _lotRef,
      'movedToOrigin': true,
      'movedFromLot': _lotB,
      'startedBy': _guard,
      'vehicle': _vehicleCard,
      'signatureUrl': '/api/v1/files/signatures/abc.png',
      'returnLot': null,
      'endedBy': null,
      'endedByAdmin': false,
      'endNote': null,
      'warnings': <Object>[],
      'reminders': [
        {'number': 1, 'sentAtUtc': '2026-11-27T20:00:00Z'},
      ],
    });

    expect(trip.id, 42);
    expect((trip.isActive, trip.isOverdue), (true, true));
    expect(trip.startedAtUtc, DateTime.utc(2026, 11, 27, 8, 15));
    expect(trip.startedAtUtc.isUtc, isTrue);
    expect((trip.originLot.code, trip.movedToOrigin, trip.movedFromLot!.code), ('TEST-A', true, 'TEST-B'));
    expect(trip.startedBy.fullName, 'Test Guard One');
    expect((trip.vehicle.status, trip.vehicle.currentLot), (VehicleStatus.active, null));
    expect(trip.reminders.single.number, 1);
  });

  test('a trip ended by an admin keeps who ended it and why', () {
    final trip = TripSummary.fromJson({
      ..._openTrip,
      'status': 'Ended',
      'endedAtUtc': '2026-11-27T09:45:00Z',
      'totalSeconds': 5400,
      'returnLot': null,
      'endedBy': {'id': 1, 'loginId': 'ADM2600001', 'fullName': 'Test Admin', 'photoUrl': null},
      'endedByAdmin': true,
    });

    expect((trip.isActive, trip.endedByAdmin, trip.endedBy!.loginId, trip.returnLot), (false, true, 'ADM2600001', null));
  });

  test('a lookup tells Out from In', () {
    final out = VehicleLookup.fromJson({
      'vehicle': {..._vehicleCard, 'status': 'Available', 'currentLot': _lotB},
      'direction': 'Out',
      'blockReason': null,
      'movesToYourLot': true,
      'openTrip': null,
      'yourLot': _lotRef,
      'space': {'vehicleTypeId': 1, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': 5, 'baselineOccupied': 0, 'occupied': 2, 'available': 3},
    });
    final blocked = VehicleLookup.fromJson({
      'vehicle': {..._vehicleCard, 'status': 'UnderMaintenance'},
      'direction': 'Out',
      'blockReason': {'code': 'VEHICLE_NOT_AVAILABLE', 'message': 'Under maintenance.'},
      'movesToYourLot': false,
      'openTrip': null,
      'yourLot': _lotRef,
      'space': null,
    });
    final coming = VehicleLookup.fromJson({
      'vehicle': _vehicleCard,
      'direction': 'In',
      'blockReason': null,
      'movesToYourLot': false,
      'openTrip': _openTrip,
      'yourLot': _lotRef,
      'space': null,
    });

    expect((out.direction, out.canStart, out.movesToYourLot, out.space!.available), (ScanDirection.goingOut, true, true, 3));
    expect((blocked.canStart, blocked.blockReason!.message), (false, 'Under maintenance.'));
    expect((coming.isComingIn, coming.canStart, coming.openTrip!.originLot.code), (true, false, 'TEST-B'));
  });

  test('my trips lists open trips, those ended today and the last Outs and Ins', () {
    final mine = GuardTrips.fromJson({
      'open': [_openTrip],
      'endedToday': <Object>[],
      'recent': [
        {'action': 'In', 'atUtc': '2026-12-09T06:30:00Z', 'trip': _openTrip},
        {'action': 'Out', 'atUtc': '2026-12-09T06:00:00Z', 'trip': _openTrip},
      ],
    });

    expect(mine.open.single.id, 42);
    expect(mine.endedToday, isEmpty);
    expect(mine.recent.map((a) => (a.isOut, a.atUtc.hour, a.trip.id)), [(false, 6, 42), (true, 6, 42)]);
  });

  test('lot parses totals and per-type capacity (null when not set)', () {
    final lot = Lot.fromJson({
      'id': 1,
      'code': 'TEST-A',
      'name': 'Test Lot A',
      'address': 'Somewhere',
      'contactName': 'Test Contact',
      'contactNumber': '+971500000001',
      'opensAt': null,
      'closesAt': null,
      'lotType': 'Underground',
      'isActive': true,
      'baselineOccupied': 0,
      'total': {'capacity': 30, 'occupied': 27, 'available': 3, 'isFull': false, 'isOverCapacity': false},
      'byType': [
        {'vehicleTypeId': 1, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': 15, 'baselineOccupied': 0, 'occupied': 2, 'available': 13},
        {'vehicleTypeId': 2, 'type': 'Test Bus', 'category': 'Test Car', 'capacity': null, 'baselineOccupied': 0, 'occupied': 0, 'available': null},
      ],
      'rowVersion': 'AAAAAAAAB9E=',
    });

    expect(lot.lotType, LotType.underground);
    expect(lot.hours, 'Open 24 hours');
    expect(lot.total.fill, closeTo(.9, .001));
    expect(lot.byType.last.capacity, isNull);
  });

  test('unknown enum values from a newer server fall back instead of crashing', () {
    final item = AppNotification.fromJson({
      'id': 9,
      'type': 'SomethingNew',
      'title': 't',
      'body': 'b',
      'targetType': null,
      'targetId': null,
      'createdAtUtc': '2026-11-27T08:15:00Z',
      'readAtUtc': null,
    });

    expect(item.type, NotificationType.unknown);
    expect(item.isRead, isFalse);
  });

  test('enum names are sent in the API casing', () {
    expect(apiName(VehicleStatus.underMaintenance), 'UnderMaintenance');
    expect(apiName(TripStatus.active), 'Active');
  });

  test('me reads a guard and their lot', () {
    final me = Me.fromJson({
      'id': 7,
      'loginId': 'DM2600001',
      'role': 'Guard',
      'fullName': 'Test Guard One',
      'mobile': '+971500000011',
      'email': null,
      'photoUrl': null,
      'lot': _lotRef,
    });
    final noLot = Me.fromJson({'id': 8, 'loginId': 'DM2600002', 'role': 'Guard', 'fullName': 'New Guard', 'mobile': '+971500000012', 'lot': null});

    expect((me.role, me.firstName, me.lot!.name), (UserRole.guard, 'Test', 'Test Lot A'));
    expect(noLot.lot, isNull);
  });
}
