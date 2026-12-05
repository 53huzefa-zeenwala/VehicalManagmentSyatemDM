import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// JSON shaped as the API's ProfileResponse returns it (API_DOCUMENTATION.md, profiles).
const _lot = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};
const _lotB = {'id': 2, 'code': 'TEST-B', 'name': 'Test Lot B'};
const _driver = {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Driver One'};
const _vehicle = {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'};

Map<String, Object?> _profile({String role = 'Staff', Map<String, Object?>? lockout, String? lastSeen = '2026-12-05T06:00:00Z'}) => {
  'id': 7,
  'loginId': 'DM2600001',
  'role': role,
  'fullName': 'Test Driver One',
  'mobile': '+971500000011',
  'email': null,
  'licenceNumber': role == 'Staff' ? 'LIC-1' : null,
  'photoUrl': null,
  'isActive': true,
  'isBusy': true,
  'memberSinceUtc': '2026-11-01T08:00:00Z',
  'lastSeenAtUtc': lastSeen,
  'appVersion': '1.1.0',
  'lockout': lockout,
  'thisMonth': {'trips': 3, 'transfers': 1, 'seconds': 5400, 'requests': 1},
  'allTime': {'trips': 12, 'transfers': 4, 'seconds': 36000, 'requests': 2},
  'recentTrips': [
    {
      'id': 42,
      'status': 'Ended',
      'startedAtUtc': '2026-12-05T04:00:00Z',
      'endedAtUtc': '2026-12-05T05:30:00Z',
      'totalSeconds': 5400,
      'isOverdue': false,
      'originLot': _lot,
      'returnLot': _lot,
      'destination': {'locationId': 5, 'area': 'Test Downtown', 'location': 'Test Mall'},
      'currentStaff': _driver,
      'currentVehicle': _vehicle,
      'segmentCount': 1,
      'endedByAdmin': false,
      'hasOpenRequest': false,
    },
  ],
  'recentTransfers': [
    {
      'id': 8,
      'status': 'InTransit',
      'vehicle': _vehicle,
      'fromLot': _lot,
      'toLot': _lotB,
      'note': null,
      'createdBy': {'id': 1, 'loginId': 'ADM2600001', 'fullName': 'Test Admin'},
      'createdAtUtc': '2026-12-05T06:00:00Z',
      'driver': _driver,
      'departedAtUtc': '2026-12-05T06:10:00Z',
      'drivingSeconds': 600,
      'isOverdue': false,
      'warnings': <Object>[],
    },
  ],
};

Future<void> _show(WidgetTester tester, Profile profile, {bool own = false, List<int>? opened}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: ProfileSections(
          profile: profile,
          own: own,
          onOpenTrip: (id) => opened?.add(id),
          onOpenTransfer: (id) => opened?.add(-id),
        ),
      ),
    ),
  ),
);

void main() {
  test('a profile parses its account, activity and latest items', () {
    final p = Profile.fromJson(_profile(lockout: {'failedSignIns': 2, 'lockedUntilUtc': '2026-12-05T07:00:00Z'}));

    expect((p.role, p.isStaff, p.isBusy, p.appVersion), (UserRole.staff, true, true, '1.1.0'));
    expect(p.memberSinceUtc, DateTime.utc(2026, 11, 1, 8));
    expect(p.lastSeenAtUtc, DateTime.utc(2026, 12, 5, 6));
    expect((p.lockout!.failedSignIns, p.lockout!.lockedUntilUtc), (2, DateTime.utc(2026, 12, 5, 7)));
    expect((p.thisMonth.trips, p.thisMonth.seconds, p.allTime.transfers, p.allTime.requests), (3, 5400, 4, 2));
    expect(p.recentTrips.single.id, 42);
    expect((p.recentTransfers.single.id, p.recentTransfers.single.status), (8, TransferStatus.inTransit));
    expect(Profile.fromJson(_profile(lastSeen: null)).lastSeenAtUtc, isNull);
  });

  test('last seen reads as recent words, then GST times', () {
    final now = DateTime.utc(2026, 12, 5, 10); // 14:00 GST
    expect(lastSeenLabel(now.subtract(const Duration(minutes: 3)), now), 'Just now');
    expect(lastSeenLabel(now.subtract(const Duration(minutes: 25)), now), '25 min ago');
    expect(lastSeenLabel(DateTime.utc(2026, 12, 5, 5, 40), now), 'Today 09:40');
    expect(lastSeenLabel(DateTime.utc(2026, 12, 4, 14, 2), now), 'Yesterday 18:02');
    expect(lastSeenLabel(DateTime.utc(2026, 12, 1, 14, 2), now), '1 Dec, 18:02');
  });

  testWidgets('a staff member seen by an admin: status, last seen, sign-in, activity, latest items', (tester) async {
    final opened = <int>[];
    await _show(tester, Profile.fromJson(_profile(lockout: {'failedSignIns': 2, 'lockedUntilUtc': null})), opened: opened);

    expect(find.text('Driving now'), findsOneWidget);
    expect(find.text('Last seen'), findsOneWidget);
    expect(find.text('1.1.0'), findsOneWidget);
    expect(find.text('2 failed tries'), findsOneWidget);
    expect(find.text('Transfers driven'), findsOneWidget);
    expect(find.text('Time driving'), findsOneWidget);
    expect(find.text('1h 30m'), findsNWidgets(2)); // this month, and the trip's total
    expect(find.text('Latest trips'), findsOneWidget);
    expect(find.text('Test Lot A → Test Lot B'), findsOneWidget);

    await tester.tap(find.text('Test Lot A → Test Mall · Test Downtown'));
    await tester.ensureVisible(find.text('Test Lot A → Test Lot B'));
    await tester.tap(find.text('Test Lot A → Test Lot B'));
    expect(opened, [42, -8]);
  });

  testWidgets('long totals fit a 360 dp phone with large text', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final json = _profile();
    final profile = Profile.fromJson({
      ...json,
      'thisMonth': {'trips': 1234, 'transfers': 456, 'seconds': 635400, 'requests': 12}, // 176h 30m
      'allTime': {'trips': 98765, 'transfers': 4321, 'seconds': 4464300, 'requests': 345}, // 1240h
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProfileSections(profile: profile, onOpenTrip: (_) {}, onOpenTransfer: (_) {}),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('176h'), findsOneWidget); // whole hours from 100 h
    expect(find.text('1240h'), findsOneWidget);
    expect(find.text('98765'), findsOneWidget);
  });

  testWidgets('own profile hides last seen and sign-in; an admin sees what they closed and created', (tester) async {
    await _show(tester, Profile.fromJson({..._profile(role: 'Admin'), 'isBusy': false}), own: true);

    expect(find.text('Last seen'), findsNothing);
    expect(find.text('Sign-in'), findsNothing);
    expect(find.text('Driving now'), findsNothing);
    expect(find.text('Trips closed'), findsNWidgets(2)); // activity row and section
    expect(find.text('Transfers created'), findsNWidgets(2));
    expect(find.text('Requests answered'), findsOneWidget);
    expect(find.text('Time driving'), findsNothing);
  });
}
