import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// JSON shaped as the API's ProfileResponse returns it (API_DOCUMENTATION.md, profiles).
const _lot = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};
const _lotB = {'id': 2, 'code': 'TEST-B', 'name': 'Test Lot B'};
const _guard = {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Guard One'};
const _vehicle = {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'};

Map<String, Object?> _profile({String role = 'Guard', Map<String, Object?>? lockout, String? lastSeen = '2026-12-05T06:00:00Z'}) => {
  'id': 7,
  'loginId': 'DM2600001',
  'role': role,
  'fullName': 'Test Guard One',
  'mobile': '+971500000011',
  'email': null,
  'photoUrl': null,
  'lot': role == 'Guard' ? _lot : null,
  'isActive': true,
  'memberSinceUtc': '2026-11-01T08:00:00Z',
  'lastSeenAtUtc': lastSeen,
  'appVersion': '2.0.0',
  'lockout': lockout,
  'thisMonth': {'started': 3, 'ended': 2},
  'allTime': {'started': 12, 'ended': 10},
  'recentTrips': [
    {
      'id': 42,
      'status': 'Ended',
      'startedAtUtc': '2026-12-05T04:00:00Z',
      'endedAtUtc': '2026-12-05T05:30:00Z',
      'totalSeconds': 5400,
      'isOverdue': false,
      'originLot': _lot,
      'returnLot': _lotB,
      'startedBy': _guard,
      'endedBy': _guard,
      'endedByAdmin': false,
      'vehicle': _vehicle,
    },
  ],
};

Future<void> _show(WidgetTester tester, Profile profile, {bool own = false, List<int>? opened}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: ProfileSections(profile: profile, own: own, onOpenTrip: (id) => opened?.add(id)),
      ),
    ),
  ),
);

void main() {
  test('a profile parses its account, lot, activity and latest trips', () {
    final p = Profile.fromJson(_profile(lockout: {'failedSignIns': 2, 'lockedUntilUtc': '2026-12-05T07:00:00Z'}));

    expect((p.role, p.isGuard, p.lot!.name, p.appVersion), (UserRole.guard, true, 'Test Lot A', '2.0.0'));
    expect(p.memberSinceUtc, DateTime.utc(2026, 11, 1, 8));
    expect(p.lastSeenAtUtc, DateTime.utc(2026, 12, 5, 6));
    expect((p.lockout!.failedSignIns, p.lockout!.lockedUntilUtc), (2, DateTime.utc(2026, 12, 5, 7)));
    expect((p.thisMonth.started, p.thisMonth.ended, p.allTime.started, p.allTime.ended), (3, 2, 12, 10));
    expect(p.recentTrips.single.id, 42);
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

  testWidgets('a guard seen by an admin: status, lot, last seen, sign-in, activity, latest trips', (tester) async {
    final opened = <int>[];
    await _show(tester, Profile.fromJson(_profile(lockout: {'failedSignIns': 2, 'lockedUntilUtc': null})), opened: opened);

    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Test Lot A'), findsOneWidget);
    expect(find.text('Last seen'), findsOneWidget);
    expect(find.text('2.0.0'), findsOneWidget);
    expect(find.text('2 failed tries'), findsOneWidget);
    expect(find.text('Trips started'), findsOneWidget);
    expect(find.text('Trips ended'), findsOneWidget);
    expect(find.text('Latest trips'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);

    await tester.tap(find.text('Test Lot A → Test Lot B'));
    expect(opened, [42]);
  });

  testWidgets('large counts fit a 360 dp phone with large text', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final profile = Profile.fromJson({
      ..._profile(),
      'thisMonth': {'started': 1234, 'ended': 1230},
      'allTime': {'started': 98765, 'ended': 98760},
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProfileSections(profile: profile, onOpenTrip: (_) {}),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('98765'), findsOneWidget);
  });

  testWidgets('own profile hides last seen and sign-in; an admin sees only the trips they ended', (tester) async {
    await _show(tester, Profile.fromJson(_profile(role: 'Admin')), own: true);

    expect(find.text('Last seen'), findsNothing);
    expect(find.text('Sign-in'), findsNothing);
    expect(find.text('Lot'), findsNothing);
    expect(find.text('Trips started'), findsNothing);
    expect(find.text('Trips ended'), findsNWidgets(2)); // activity row and section
  });

  testWidgets("without a trip action the latest trips aren't shown (a guard's own Profile)", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: ProfileSections(profile: Profile.fromJson(_profile()), own: true))),
      ),
    );

    expect(find.text('Trips started'), findsOneWidget); // activity stays
    expect(find.text('Latest trips'), findsNothing);
    expect(find.text('Test Lot A → Test Lot B'), findsNothing);
  });
}
