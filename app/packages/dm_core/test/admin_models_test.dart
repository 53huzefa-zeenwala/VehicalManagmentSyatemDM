import 'package:dm_core/dm_core.dart';
import 'package:flutter_test/flutter_test.dart';

// JSON shaped exactly as the API's admin DTOs return it (API_DOCUMENTATION.md §4.3–4.13).
const _lotRef = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};
const _guardRef = {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Guard One', 'photoUrl': null};
const _vehicleRef = {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'};

void main() {
  test('vehicle detail keeps the QR token, lot, "Not at a lot" flag and rowVersion', () {
    final v = VehicleDetail.fromJson({
      'id': 12,
      'registrationNumber': 'D 01423',
      'categoryId': 1,
      'category': 'Truck',
      'vehicleTypeId': 2,
      'type': 'Garbage truck',
      'brand': 'Isuzu',
      'model': 'NPR',
      'colour': 'White',
      'photoUrl': '/api/v1/files/vehicles/abc.jpg',
      'status': 'UnderMaintenance',
      'currentLot': _lotRef,
      'isNotAtLot': false,
      'qrToken': 'q8Jd0abc',
      'createdAtUtc': '2026-11-27T08:00:00Z',
      'updatedAtUtc': '2026-11-27T09:00:00Z',
      'rowVersion': 'AAAAAAAAB9E=',
    });

    expect(v.status, VehicleStatus.underMaintenance);
    expect(v.currentLot!.code, 'TEST-A');
    expect(v.qrToken, 'q8Jd0abc');
    expect(v.rowVersion, 'AAAAAAAAB9E=');
    expect(v.ref.registrationNumber, 'D 01423');
  });

  test('dashboard parses figures, the 24 hourly counts and needs-attention lists', () {
    final d = Dashboard.fromJson({
      'onTripNow': 14,
      'tripsToday': 63,
      'secondsOutToday': 151200,
      'freeSpaces': 212,
      'tripsPerHourToday': [for (var h = 0; h < 24; h++) {'hour': h, 'trips': h == 9 ? 5 : 0}],
      'needsAttention': {
        'overdueTrips': 1,
        'overdueTripList': [
          {
            'id': 4,
            'status': 'Active',
            'startedAtUtc': '2026-11-27T05:00:00Z',
            'isOverdue': true,
            'originLot': _lotRef,
            'returnLot': null,
            'startedBy': _guardRef,
            'endedBy': null,
            'endedByAdmin': false,
            'vehicle': _vehicleRef,
          },
        ],
        'vehiclesNotAtLot': 1,
        'vehiclesNotAtLotList': [_vehicleRef],
        'lotsOverCapacity': [
          {'lot': _lotRef, 'capacity': 60, 'occupied': 61},
        ],
        'guardsWithoutLot': 1,
        'guardsWithoutLotList': [_guardRef],
      },
      'lotFill': [
        {'lotId': 1, 'name': 'Test Lot A', 'occupied': 61, 'capacity': 60},
      ],
    });

    expect(d.tripsPerHourToday, hasLength(24));
    expect(d.tripsPerHourToday[9].trips, 5);
    expect(d.needsAttention.overdueTripList.single.isOverdue, isTrue);
    expect(d.needsAttention.lotsOverCapacity.single.occupied, 61);
    expect(d.needsAttention.guardsWithoutLotList.single.loginId, 'DM2600001');
    expect(d.needsAttention.isEmpty, isFalse);
    expect(d.lotFill.single.isOverCapacity, isTrue);
  });

  test('a guard keeps their lot, or none until an admin sets it', () {
    final guard = Guard.fromJson({
      ..._guardRef,
      'mobile': '+971500000011',
      'email': null,
      'lot': _lotRef,
      'isActive': true,
      'createdAtUtc': '2026-11-27T08:00:00Z',
      'rowVersion': 'AAAAAAAAB9E=',
    });
    final noLot = Guard.fromJson({..._guardRef, 'mobile': '+971500000012', 'lot': null, 'isActive': true, 'rowVersion': 'x'});

    expect((guard.lot!.code, guard.rowVersion), ('TEST-A', 'AAAAAAAAB9E='));
    expect(noLot.lot, isNull);
  });

  test('lot input sends no coordinates (D-056) and upper-cases the code', () {
    const input = LotInput(
      code: 'aqd',
      name: ' Al Qusais Depot ',
      address: 'Street 1',
      contactName: 'Imran',
      contactNumber: '+971500000001',
      lotType: LotType.underground,
      totalCapacity: 80,
      baselineOccupied: 5,
      typeCapacities: [TypeCapacityInput(vehicleTypeId: 2, capacity: 20, baselineOccupied: 1)],
    );

    final json = input.toJson();

    expect(json.containsKey('latitude'), isFalse);
    expect(json.containsKey('longitude'), isFalse);
    expect(json['code'], 'AQD');
    expect(json['name'], 'Al Qusais Depot');
    expect(json['lotType'], 'Underground');
    expect(json['opensAt'], isNull);
    expect(json['typeCapacities'], [
      {'vehicleTypeId': 2, 'capacity': 20, 'baselineOccupied': 1},
    ]);
  });

  test('lot reads admin fields: active flag, baseline per type and rowVersion', () {
    final lot = Lot.fromJson({
      'id': 1,
      'code': 'TEST-A',
      'name': 'Test Lot A',
      'address': 'Somewhere',
      'contactName': 'Test',
      'contactNumber': '+971500000001',
      'opensAt': null,
      'closesAt': null,
      'lotType': 'Open',
      'isActive': false,
      'baselineOccupied': 3,
      'total': {'capacity': 50, 'occupied': 10, 'available': 40, 'isFull': false, 'isOverCapacity': false},
      'byType': [
        {'vehicleTypeId': 2, 'type': 'Sedan', 'category': 'Car', 'capacity': 20, 'baselineOccupied': 2, 'occupied': 4, 'available': 16},
      ],
      'rowVersion': 'AAAAAAAAB9E=',
    });

    expect(lot.isActive, isFalse);
    expect(lot.baselineOccupied, 3);
    expect(lot.byType.single.baselineOccupied, 2);
    expect(lot.rowVersion, 'AAAAAAAAB9E=');
    expect(lot.hours, 'Open 24 hours');
  });

  test('audit entry keeps before/after field maps', () {
    final entry = AuditEntry.fromJson({
      'id': 9,
      'atUtc': '2026-11-27T10:00:00Z',
      'user': {'id': 1, 'loginId': 'ADM2600001', 'fullName': 'Admin User'},
      'action': 'StatusChange',
      'entityType': 'Vehicle',
      'entityId': 12,
      'before': {'Status': 'Available'},
      'after': {'Status': 'UnderMaintenance'},
    });

    expect(entry.user.loginId, 'ADM2600001');
    expect(entry.before!['Status'], 'Available');
    expect(entry.after!['Status'], 'UnderMaintenance');
  });

  test('vehicle hours report parses rows, trip counts and per-day seconds', () {
    final report = VehicleHoursReport.fromJson({
      'totalSeconds': 7200,
      'vehicles': 1,
      'rows': [
        {
          'vehicle': _vehicleRef,
          'trips': 1,
          'totalSeconds': 7200,
          'days': [
            {'date': '2026-11-14', 'seconds': 3600},
            {'date': '2026-11-15', 'seconds': 3600},
          ],
        },
      ],
    });

    expect(report.rows.single.days.map((d) => d.date), ['2026-11-14', '2026-11-15']);
    expect((report.rows.single.vehicle.registrationNumber, report.rows.single.trips), ('TEST-1001', 1));
  });

  test('a stale rowVersion is recognised as a conflict', () {
    const conflict = ApiException(status: 409, code: 'CONCURRENCY_CONFLICT', title: 'Changed', detail: 'Reload.');
    const other = ApiException(status: 409, code: 'DUPLICATE_VALUE', title: 'Duplicate', detail: 'Exists.');

    expect(conflict.isConflict, isTrue);
    expect(other.isConflict, isFalse);
  });

  test('app versions compare by number, not text', () {
    expect(compareAppVersions('1.0.10', '1.0.9'), greaterThan(0));
    expect(compareAppVersions('1.0.2', '1.0.2'), 0);
    expect(compareAppVersions('1.0', '1.0.0'), 0);
    expect(compareAppVersions('1.0.2+2003', '1.0.3'), lessThan(0));
    expect(compareAppVersions('2.0.0', '1.9.9'), greaterThan(0));
  });

  test('settings keep the minimum app versions; versions in use parse per app', () {
    final s = AppSettings.fromJson({
      'guardIdPrefix': 'DM',
      'reminderRepeatMinutes': 30,
      'minGuardAppVersion': '1.0.2',
      'minAdminAppVersion': null,
      'rowVersion': 'AAAAAAAAB9E=',
    });
    expect((s.guardIdPrefix, s.minGuardAppVersion, s.minAdminAppVersion), ('DM', '1.0.2', null));

    final v = AppVersions.fromJson({
      'guard': [
        {'version': '1.0.3', 'people': 5},
        {'version': '1.0.2', 'people': 2},
      ],
      'guardNotSeen': 1,
      'admin': [
        {'version': '1.0.2', 'people': 1},
      ],
      'adminNotSeen': 0,
    });
    expect(v.guard.map((u) => (u.version, u.people)), [('1.0.3', 5), ('1.0.2', 2)]);
    expect((v.guardNotSeen, v.admin.single.version, v.adminNotSeen), (1, '1.0.2', 0));
  });

  test('parking parses lots with their vehicles, and vehicles out on a trip or not at a lot', () {
    final p = Parking.fromJson({
      'lots': [
        {
          'lot': _lotRef,
          'isActive': true,
          'total': {'capacity': 10, 'occupied': 1, 'available': 9, 'isFull': false, 'isOverCapacity': false},
          'byType': [
            {'vehicleTypeId': 2, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': null, 'baselineOccupied': 0, 'occupied': 1, 'available': null},
          ],
          'vehicles': [
            {..._vehicleRef, 'status': 'Available', 'trip': null},
          ],
        },
      ],
      'onTrip': [
        {
          ..._vehicleRef,
          'id': 5,
          'status': 'Active',
          'trip': {'id': 41, 'startedBy': 'Test Guard One', 'originLot': 'Test Lot A', 'startedAtUtc': '2026-12-05T07:00:00Z', 'isOverdue': true},
        },
      ],
      'notAtLot': [
        {..._vehicleRef, 'id': 6, 'status': 'UnderMaintenance', 'trip': null},
      ],
    });

    final lot = p.lots.single;
    expect((lot.lot.code, lot.total.available, lot.byType.single.capacity, lot.vehicles.single.trip), ('TEST-A', 9, null, null));
    final trip = p.onTrip.single.trip!;
    expect((trip.id, trip.startedBy, trip.originLot, trip.isOverdue, trip.startedAtUtc.isUtc), (41, 'Test Guard One', 'Test Lot A', true, true));
    expect(p.notAtLot.single.status, VehicleStatus.underMaintenance);
  });

  test('an over-capacity row names its vehicle type, or none for the whole lot', () {
    final whole = LotAttention.fromJson({'lot': _lotRef, 'capacity': 10, 'occupied': 11, 'category': null, 'type': null});
    final type = LotAttention.fromJson({'lot': _lotRef, 'capacity': 2, 'occupied': 3, 'category': 'Test Car', 'type': 'Test Sedan'});

    expect((whole.type, whole.occupied), (null, 11));
    expect((type.category, type.type, type.capacity), ('Test Car', 'Test Sedan', 2));
  });
}
