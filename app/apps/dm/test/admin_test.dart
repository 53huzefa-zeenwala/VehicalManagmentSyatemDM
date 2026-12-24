import 'package:dm/admin/features/accounts.dart';
import 'package:dm/admin/features/categories.dart';
import 'package:dm/admin/features/dashboard.dart';
import 'package:dm/admin/features/guards.dart';
import 'package:dm/admin/features/live.dart';
import 'package:dm/admin/features/lots.dart';
import 'package:dm/admin/features/qr_labels.dart';
import 'package:dm/admin/features/settings.dart';
import 'package:dm/admin/features/trip_detail.dart';
import 'package:dm/admin/features/vehicles.dart';
import 'package:dm/admin/state.dart';
import 'package:dm/admin/widgets/admin_widgets.dart';
import 'package:dm/admin/widgets/live_refresh.dart';
import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeSession extends SessionController {
  _FakeSession(this.initial);

  final SessionState initial;

  @override
  SessionState build() => initial;
}

/// Settings, the versions in use (D-058) and two guards; anything else a screen asks for fails the test.
class _FakeRepos implements AdminRepos {
  @override
  Future<AppSettings> settings() async => const AppSettings(
    guardIdPrefix: 'DM',
    reminderRepeatMinutes: 30,
    rowVersion: 'AAAAAAAAB9E=',
  );

  @override
  Future<AppVersions> appVersions() async => const AppVersions(
    guard: [VersionUsage(version: '1.0.3', people: 5), VersionUsage(version: '1.0.2', people: 2)],
    guardNotSeen: 1,
    admin: [VersionUsage(version: '0.0.0', people: 1)],
    adminNotSeen: 0,
  );

  @override
  Future<PagedResult<Guard>> guards({String? search, bool? isActive, int? lotId, int page = 1}) async => PagedResult(
    items: [_guard(7, 'Test Guard One', lot: _lotA), _guard(8, 'Test Guard Two')],
    page: 1,
    pageSize: 50,
    totalCount: 2,
  );

  /// A guard whose lot was deactivated after it was set.
  @override
  Future<Guard> guard(int id) async => _guard(id, 'Test Guard Nine', lot: const {'id': 2, 'code': 'TEST-2', 'name': 'Old Lot'});

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

/// One category with two types; deleting Van is refused as the API does while it has vehicles (D-091).
class _CategoryRepos extends _FakeRepos {
  final types = ['Sedan', 'Van'];

  @override
  Future<List<VehicleCategory>> categories({bool includeInactive = true}) async => [
    VehicleCategory(
      id: 1,
      name: 'Car',
      isActive: true,
      types: [for (final (i, name) in types.indexed) VehicleTypeItem(id: name == 'Van' ? 12 : 11 + i, name: name, isActive: true)],
    ),
  ];

  @override
  Future<void> deleteType(int id) async {
    if (id == 12) {
      throw const ApiException(status: 409, code: 'TYPE_IN_USE', title: 'Type in use', detail: 'Van still has 1 vehicle.');
    }
    types.remove('Sedan');
  }
}

const _lotA = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};

Guard _guard(int id, String name, {Map<String, Object?>? lot}) => Guard.fromJson({
  'id': id,
  'loginId': 'DM260000$id',
  'fullName': name,
  'mobile': '+97150000000$id',
  'email': null,
  'photoUrl': null,
  'lot': lot,
  'isActive': true,
  'createdAtUtc': '2026-11-01T08:00:00Z',
  'rowVersion': 'AAAAAAAAB9E=',
});

Lot _lot(int id, String name, {bool active = true}) => Lot.fromJson({
  'id': id,
  'code': 'TEST-$id',
  'name': name,
  'address': 'Test Street $id',
  'contactName': 'Test Contact',
  'contactNumber': '+971500000099',
  'isActive': active,
  'total': {'capacity': 10, 'occupied': 2, 'available': 8, 'isFull': false, 'isOverCapacity': false},
  'byType': <Object>[],
  'baselineOccupied': 0,
  'rowVersion': 'AAAAAAAAB9E=',
});

class _OutdatedSession extends SessionController {
  bool signedOut = false;

  @override
  SessionState build() => const UpdateRequired(
    'This version of DM (1.0.1) is no longer supported. Install version 1.0.2 or newer from your admin.',
  );

  @override
  Future<void> logout() async => signedOut = true;
}

const _me = Me(id: 1, loginId: 'ADM2600001', role: UserRole.admin, fullName: 'Admin User', mobile: '+971500000001');

Dashboard _dashboard({bool attention = true}) => Dashboard.fromJson({
  'onTripNow': 3,
  'tripsToday': 12,
  'secondsOutToday': 5400,
  'freeSpaces': 47,
  'tripsPerHourToday': [for (var h = 0; h < 24; h++) {'hour': h, 'trips': h == 8 ? 4 : 0}],
  'needsAttention': {
    'overdueTrips': 0,
    'overdueTripList': <Object>[],
    'vehiclesNotAtLot': attention ? 1 : 0,
    'vehiclesNotAtLotList': [
      if (attention) {'id': 3, 'registrationNumber': 'TEST-1003', 'category': 'Test Car', 'type': 'Test Sedan'},
    ],
    'lotsOverCapacity': <Object>[],
    'guardsWithoutLot': attention ? 1 : 0,
    'guardsWithoutLotList': [
      if (attention) {'id': 8, 'loginId': 'DM2600008', 'fullName': 'Test Guard Two', 'photoUrl': null},
    ],
  },
});

final _parking = Parking.fromJson({
  'lots': [
    {
      'lot': {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'},
      'isActive': true,
      'total': {'capacity': 2, 'occupied': 3, 'available': -1, 'isFull': true, 'isOverCapacity': true},
      'byType': [
        {'vehicleTypeId': 2, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': 2, 'baselineOccupied': 0, 'occupied': 3, 'available': -1},
        {'vehicleTypeId': 3, 'type': 'Test Van', 'category': 'Test Car', 'capacity': null, 'baselineOccupied': 0, 'occupied': 0, 'available': null},
      ],
      'vehicles': [
        {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan', 'status': 'Available'},
        {
          'id': 4,
          'registrationNumber': 'TEST-1002',
          'category': 'Test Car',
          'type': 'Test Sedan',
          'status': 'Available',
        },
        {'id': 6, 'registrationNumber': 'TEST-1006', 'category': 'Test Car', 'type': 'Test Sedan', 'status': 'UnderMaintenance'},
      ],
    },
  ],
  'onTrip': [
    {
      'id': 5,
      'registrationNumber': 'TEST-1005',
      'category': 'Test Car',
      'type': 'Test Sedan',
      'status': 'Active',
      'trip': {'id': 41, 'startedBy': 'Test Guard Two', 'originLot': 'Test Lot A', 'startedAtUtc': '2026-12-05T07:00:00Z', 'isOverdue': false},
    },
  ],
  'notAtLot': <Object>[],
});

Widget _app(Widget child, {List<Override> overrides = const [], bool dark = false}) => ProviderScope(
  overrides: [
    appRoleProvider.overrideWith((ref) => UserRole.admin),
    sessionProvider.overrideWith(() => _FakeSession(const SignedIn(_me))),
    unreadCountProvider.overrideWith((ref) async => 2),
    ...overrides,
  ],
  child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: child),
);

/// Cards are white in the dark theme too (D-090), so every text on one needs dark ink: contrast 4.5 against white.
/// Catches colours taken from the page instead of the card.
void _expectReadableCards(WidgetTester tester) {
  final texts = find.descendant(of: find.byType(AppCard), matching: find.byType(RichText));
  expect(texts, findsWidgets);
  for (final text in tester.widgetList<RichText>(texts)) {
    final color = text.text.style?.color;
    if (color == null) {
      continue;
    }
    final contrast = 1.05 / (color.computeLuminance() + .05);
    expect(contrast, greaterThanOrEqualTo(4.5), reason: '"${text.text.toPlainText()}" is $color on a white card');
  }
}

TripDetail _trip({String status = 'Active', Map<String, Object?>? endedBy, String? endNote}) => TripDetail.fromJson({
  'id': 41,
  'status': status,
  'startedAtUtc': '2026-12-05T06:00:00Z',
  'endedAtUtc': status == 'Active' ? null : '2026-12-05T09:00:00Z',
  'totalSeconds': status == 'Active' ? null : 10800,
  'isOverdue': false,
  'nextReminderAtUtc': null,
  'originLot': _lotA,
  'movedToOrigin': false,
  'movedFromLot': null,
  'startedBy': {'id': 7, 'loginId': 'DM2600007', 'fullName': 'Test Guard One', 'photoUrl': null},
  'vehicle': {
    'id': 3,
    'registrationNumber': 'TEST-1003',
    'category': 'Test Car',
    'type': 'Test Sedan',
    'brand': 'Test',
    'model': 'One',
    'colour': 'White',
    'photoUrl': null,
    'status': status == 'Active' ? 'Active' : 'Available',
    'currentLot': null,
  },
  'signatureUrl': null,
  'returnLot': null,
  'endedBy': endedBy,
  'endedByAdmin': endedBy != null,
  'endNote': endNote,
  'warnings': <Object>[],
  'reminders': <Object>[],
});

AdminAccount _admin(int id) => AdminAccount.fromJson({
  'id': id,
  'loginId': 'ADM260000$id',
  'fullName': id == 1 ? 'Admin User' : 'Other Admin',
  'mobile': '+97150000000$id',
  'email': null,
  'photoUrl': null,
  'isActive': true,
  'createdAtUtc': '2026-11-01T08:00:00Z',
  'rowVersion': 'AAAAAAAAB9E=',
});

Profile _adminProfile(int id, {Map<String, Object?>? lockout}) => Profile.fromJson({
  'id': id,
  'loginId': 'ADM260000$id',
  'role': 'Admin',
  'fullName': 'Other Admin',
  'mobile': '+97150000000$id',
  'email': null,
  'photoUrl': null,
  'lot': null,
  'isActive': true,
  'memberSinceUtc': '2026-11-01T08:00:00Z',
  'lastSeenAtUtc': null,
  'appVersion': '2.0.0',
  'lockout': lockout,
  'thisMonth': {'started': 0, 'ended': 2},
  'allTime': {'started': 0, 'ended': 9},
  'recentTrips': <Object>[],
});

void main() {
  testWidgets('a vehicle type is deleted from its menu after a confirm, and stays when it has vehicles (D-091)', (tester) async {
    final repos = _CategoryRepos();
    await tester.pumpWidget(_app(const CategoriesScreen(), overrides: [adminReposProvider.overrideWithValue(repos)]));
    await tester.pumpAndSettle();

    Future<void> choose(String type, String answer) async {
      final row = find.ancestor(of: find.text(type), matching: find.byType(Row)).first;
      await tester.tap(find.descendant(of: row, matching: find.byTooltip('More')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete $type?'), findsOneWidget);
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await choose('Sedan', 'Cancel');
    expect(repos.types, ['Sedan', 'Van']);

    await choose('Van', 'Delete');
    expect(find.textContaining('Van still has 1 vehicle.'), findsOneWidget);
    expect(find.text('Van'), findsOneWidget);

    await choose('Sedan', 'Delete');
    expect(repos.types, ['Van']);
    expect(find.text('Sedan'), findsNothing); // the list is loaded again
    expect(find.text('Car'), findsOneWidget);
  });

  testWidgets('sign-in starts on Staff; the toggle switches it to Admin (D-088)', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(() => _FakeSession(const SignedOut()))],
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );

    expect(find.text('Staff ID'), findsWidgets);
    await tester.tap(find.byKey(const Key('role-admin')));
    await tester.pump();
    expect(find.text('Admin ID'), findsWidgets);
    expect(find.text('Staff ID'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('signIn')));
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pump();
    expect(find.text('Enter your Admin ID.'), findsOneWidget);
  });

  testWidgets('dashboard shows today, the bell badge and what needs attention', (tester) async {
    await tester.pumpWidget(
      _app(const DashboardScreen(), overrides: [dashboardProvider.overrideWith((ref) async => _dashboard())]),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('On a trip now'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // unread badge
    await tester.scrollUntilVisible(find.text('1 vehicle not at a lot'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('1 vehicle not at a lot'), findsOneWidget);
    expect(find.text('TEST-1003'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('1 guard without a lot'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Test Guard Two'), findsOneWidget);
    expect(find.text('DM2600008 · can’t scan until given a lot'), findsOneWidget);
  });

  testWidgets('parking lists each lot with its types, tapping one opens its detail; then vehicles out', (tester) async {
    final container = ProviderContainer(
      overrides: [
        appRoleProvider.overrideWith((ref) => UserRole.admin),
        sessionProvider.overrideWith(() => _FakeSession(const SignedIn(_me))),
        unreadCountProvider.overrideWith((ref) async => 0),
        parkingProvider.overrideWith((ref) async => _parking),
      ],
    );
    addTearDown(container.dispose);
    container.read(liveViewProvider.notifier).state = LiveView.parking;
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const LiveScreen()),
        GoRoute(path: '/lots/:id', builder: (_, state) => Scaffold(body: Text('lot ${state.pathParameters['id']}'))),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('1 on a trip'), findsOneWidget);
    expect(find.text('Test Lot A'), findsOneWidget);
    expect(find.text('3 / 2'), findsOneWidget); // counts only, no percentage (D-085)
    expect(find.text('of 2 spaces occupied · 0 free'), findsOneWidget); // the totals line above the lots
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('1 over capacity'), findsOneWidget);
    expect(find.text('Test Sedan 3/2'), findsOneWidget); // every type, with or without a capacity
    expect(find.text('Test Van 0'), findsOneWidget);
    expect(find.text('TEST-1002'), findsNothing); // listed on the lot detail (D-077)
    expect(find.textContaining('Updated '), findsOneWidget);
    await tester.scrollUntilVisible(find.text('TEST-1005'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Test Guard Two · from Test Lot A · since '), findsOneWidget);

    await tester.scrollUntilVisible(find.text('3 vehicles here'), -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('3 vehicles here'));
    await tester.pumpAndSettle();
    expect(find.text('lot 1'), findsOneWidget);
  });

  testWidgets('live data reloads every 30 s only while its screen is on top', (tester) async {
    var loads = 0;
    final counter = FutureProvider.autoDispose<int>((ref) async => ++loads);
    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (_, _) => Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                ref.watch(counter);
                return LiveRefresh(
                  provider: counter,
                  builder: (context, status) => Column(
                    children: [
                      UpdatedLabel(status),
                      TextButton(onPressed: () => context.push('/other'), child: const Text('Open other')),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        GoRoute(path: '/other', builder: (_, _) => const Scaffold(body: Text('Other'))),
      ],
    );
    await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
    await tester.pump();
    expect(loads, 1);
    expect(find.textContaining('Updated '), findsOneWidget);

    await tester.pump(liveRefreshInterval);
    await tester.pump();
    expect(loads, 2);

    await tester.tap(find.text('Open other'));
    await tester.pumpAndSettle();
    await tester.pump(liveRefreshInterval * 3);
    expect(loads, 2); // hidden: no polling

    router.pop();
    await tester.pumpAndSettle();
    expect(loads, 3); // back in view with old data: reloads at once
    await tester.pump(liveRefreshInterval);
    await tester.pump();
    expect(loads, 4);
  });

  testWidgets('live data stops reloading while its tab is in the background', (tester) async {
    var loads = 0;
    final counter = FutureProvider.autoDispose<int>((ref) async => ++loads);
    final showing = ValueNotifier(true);
    addTearDown(showing.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: showing,
            builder: (_, on, _) => TickerMode(
              enabled: on, // what the tab bar does for the tabs not showing
              child: Consumer(
                builder: (context, ref, _) {
                  ref.watch(counter);
                  return LiveRefresh(provider: counter, builder: (_, status) => UpdatedLabel(status));
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(loads, 1);

    showing.value = false;
    await tester.pump();
    await tester.pump(liveRefreshInterval * 2);
    expect(loads, 1);

    showing.value = true;
    await tester.pump();
    await tester.pump();
    expect(loads, 2); // switched back after a while: reloads at once
  });

  testWidgets('live data follows the tab bar and screens pushed over it', (tester) async {
    var loads = 0;
    final counter = FutureProvider.autoDispose<int>((ref) async => ++loads);
    final router = GoRouter(
      initialLocation: '/a',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => Scaffold(
            body: shell,
            bottomNavigationBar: Row(
              children: [
                TextButton(onPressed: () => shell.goBranch(0), child: const Text('Tab A')),
                TextButton(onPressed: () => shell.goBranch(1), child: const Text('Tab B')),
              ],
            ),
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/a',
                  builder: (_, _) => Consumer(
                    builder: (context, ref, _) {
                      ref.watch(counter);
                      return LiveRefresh(
                        provider: counter,
                        builder: (context, _) =>
                            TextButton(onPressed: () => context.push('/detail'), child: const Text('Open detail')),
                      );
                    },
                  ),
                ),
              ],
            ),
            StatefulShellBranch(routes: [GoRoute(path: '/b', builder: (_, _) => const Text('Other tab'))]),
          ],
        ),
        GoRoute(path: '/detail', builder: (_, _) => const Scaffold(body: Text('Detail'))),
      ],
    );
    await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
    await tester.pump();
    expect(loads, 1);

    await tester.tap(find.text('Tab B'));
    await tester.pumpAndSettle();
    await tester.pump(liveRefreshInterval * 2);
    expect(loads, 1); // its tab isn't showing

    await tester.tap(find.text('Tab A'));
    await tester.pumpAndSettle();
    expect(loads, 2); // back with old data: reloads at once

    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();
    await tester.pump(liveRefreshInterval * 2);
    expect(loads, 2); // covered by a screen pushed over the tab bar

    router.pop();
    await tester.pumpAndSettle();
    expect(loads, 3);
  });

  testWidgets('live data stops while the app is in the background', (tester) async {
    var loads = 0;
    final counter = FutureProvider.autoDispose<int>((ref) async => ++loads);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(counter);
              return LiveRefresh(provider: counter, builder: (_, status) => UpdatedLabel(status));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(loads, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(liveRefreshInterval * 3); // no frames while paused; timers still run
    expect(loads, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(loads, 2);
  });

  testWidgets('a failed reload keeps the last data and says so', (tester) async {
    var loads = 0;
    final counter = FutureProvider.autoDispose<int>((ref) async {
      if (++loads > 1) {
        throw const ApiException(status: 0, code: 'NETWORK', title: 'No connection', detail: 'Check the connection.');
      }
      return 7;
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => LiveRefresh(
                provider: counter,
                builder: (_, status) => Column(
                  children: [
                    UpdatedLabel(status),
                    AsyncBody(value: ref.watch(counter), keepDataOnError: true, data: (n) => Text('Value $n')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Updated '), findsOneWidget);

    await tester.pump(liveRefreshInterval);
    await tester.pump();
    expect(loads, 2);
    expect(find.text('Value 7'), findsOneWidget);
    expect(find.textContaining("Couldn't update · showing"), findsOneWidget);
  });

  testWidgets('dashboard says all clear when nothing needs attention', (tester) async {
    await tester.pumpWidget(
      _app(const DashboardScreen(), overrides: [dashboardProvider.overrideWith((ref) async => _dashboard(attention: false))]),
    );
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(find.text('All clear'), 200, scrollable: find.byType(Scrollable).first);

    expect(find.text('All clear'), findsOneWidget);
  });

  testWidgets('vehicle form checks required fields before calling the server', (tester) async {
    await tester.pumpWidget(
      _app(
        const VehicleFormScreen(),
        overrides: [
          activeTypeOptionsProvider.overrideWith(
            (ref) async => const [TypeOption(id: 2, categoryId: 1, label: 'Test Car · Test Sedan')],
          ),
          activeLotsProvider.overrideWith((ref) async => const <Lot>[]),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();

    final button = find.ancestor(of: find.text('Add vehicle'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump();

    expect(find.text('Enter the registration number.'), findsOneWidget);
    expect(find.text('Pick a vehicle type.'), findsOneWidget);
    expect(find.text('Enter the brand.'), findsOneWidget);
  });

  testWidgets('a stale record asks to reload', (tester) async {
    var reloaded = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSaveError(
              context,
              const ApiException(status: 409, code: 'CONCURRENCY_CONFLICT', title: 'Changed', detail: 'Reload.'),
              onReload: () => reloaded = true,
            ),
            child: const Text('save'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();
    expect(find.text('Changed by someone else'), findsOneWidget);

    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();
    expect(reloaded, isTrue);
  });

  testWidgets('a QR label renders to a 50 × 70 mm PNG at 300 dpi', (tester) async {
    const label = QrLabel(
      vehicleId: 3,
      qrToken: 'q8Jd0abcdefghijklmnopq',
      registrationNumber: 'TEST-1001',
      category: 'Test Car',
      type: 'Test Sedan',
    );

    final png = (await tester.runAsync(() => renderLabelPng(label)))!;

    // PNG signature, then the IHDR width and height (big-endian) at bytes 16–23.
    expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final width = (png[16] << 24) | (png[17] << 16) | (png[18] << 8) | png[19];
    final height = (png[20] << 24) | (png[21] << 16) | (png[22] << 8) | png[23];
    expect((width, height), (591, 827));
  });

  testWidgets('a long registration gets smaller on the label and is never cut', (tester) async {
    for (final plate in ['TEST-1001', 'DXB0OAB2569', 'W' * 30]) { // 30: the longest the server takes
      final line = labelLine(plate, size: 70, maxWidth: 520, weight: FontWeight.w800, color: Colors.black);
      expect(line.width, lessThanOrEqualTo(520), reason: plate);
      expect(line.didExceedMaxLines, isFalse, reason: plate);
    }
  });

  test('date range labels and limits', () {
    final range = DateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 27));
    expect(range.label, '1 Nov – 27 Nov 2026');
    expect(DateRange.lastDays(7).to.difference(DateRange.lastDays(7).from).inDays, 6);
  });

  testWidgets('app minimums are picked from versions in use, and blocking asks first', (tester) async {
    // A tall phone, so the whole form fits without scrolling.
    tester.view
      ..physicalSize = const Size(1080, 3600)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const SettingsScreen(), overrides: [adminReposProvider.overrideWithValue(_FakeRepos())]));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('minGuardAppVersion')));
    expect(find.textContaining('Every version of DM can be used.'), findsWidgets);
    await tester.tap(find.descendant(of: find.byKey(const Key('minGuardAppVersion')), matching: find.text('No minimum (any version)')));
    await tester.pumpAndSettle();
    expect(find.text('1.0.2  ·  2 guards'), findsOneWidget);
    await tester.tap(find.text('1.0.3  ·  5 guards').last);
    await tester.pumpAndSettle();
    // 2 on 1.0.2 + 1 not seen on a recent app.
    expect(find.textContaining('3 guards blocked until they install DM 1.0.3'), findsOneWidget);

    await tester.tap(find.text('Save'));
    // The Save spinner runs while the dialog is open, so pump a fixed time instead of settling.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Block older app versions?'), findsOneWidget);
    expect(find.textContaining('3 guards must install DM 1.0.3 or newer'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Block older app versions?'), findsNothing);
  });

  testWidgets('admin minimum never offers a version newer than this app', (tester) async {
    // A tall phone, so the whole form fits without scrolling.
    tester.view
      ..physicalSize = const Size(1080, 3600)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const SettingsScreen(), overrides: [adminReposProvider.overrideWithValue(_FakeRepos())]));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('minAdminAppVersion')));
    await tester.tap(find.descendant(of: find.byKey(const Key('minAdminAppVersion')), matching: find.text('No minimum (any version)')));
    await tester.pumpAndSettle();
    // This test app is 0.0.0, so only 0.0.0 is offered.
    expect(find.text('0.0.0  ·  1 admin'), findsWidgets);
    expect(find.textContaining('1.0.3  ·'), findsNothing);
  });

  testWidgets('an outdated app shows the update screen and can still sign out', (tester) async {
    final session = _OutdatedSession();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRoleProvider.overrideWith((ref) => UserRole.admin),
          sessionProvider.overrideWith(() => session),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const UpdateRequiredScreen()),
      ),
    );

    expect(find.text('Update required'), findsOneWidget);
    expect(find.textContaining('Install version 1.0.2 or newer'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    expect(session.signedOut, isTrue);
  });

  testWidgets('a running trip can be ended by an admin; the reason and the place are required first', (tester) async {
    await tester.pumpWidget(
      _app(
        const AdminEndTripScreen(id: 41),
        overrides: [
          tripProvider(41).overrideWith((ref) async => _trip()),
          activeLotsProvider.overrideWith((ref) async => <Lot>[]),
          adminReposProvider.overrideWithValue(_FakeRepos()), // any server call would fail the test
        ],
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Not at a lot'), findsOneWidget);
    await tester.tap(find.text('End trip now'));
    await tester.pump();
    expect(find.text('Enter the reason (at least 3 characters). The guard sees it.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Never scanned In');
    await tester.tap(find.text('End trip now'));
    await tester.pump();
    expect(find.text('Pick where the vehicle is now.'), findsOneWidget);
  });

  testWidgets('a trip ended by an admin says who and why, and offers no End button', (tester) async {
    await tester.pumpWidget(
      _app(
        const TripDetailScreen(id: 41),
        overrides: [
          tripProvider(41).overrideWith(
            (ref) async => _trip(
              status: 'Ended',
              endedBy: {'id': 1, 'loginId': 'ADM2600001', 'fullName': 'Admin User'},
              endNote: 'Never scanned In',
            ),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Admin User (admin)'), findsOneWidget);
    expect(find.text('Never scanned In'), findsOneWidget);
    expect(find.text('End trip'), findsNothing);
  });

  testWidgets('a running trip says a guard ends it by scanning In, and offers End trip', (tester) async {
    await tester.pumpWidget(
      _app(const TripDetailScreen(id: 41), overrides: [tripProvider(41).overrideWith((ref) async => _trip())]),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('A guard ends the trip by scanning the vehicle In'), findsOneWidget);
    expect(find.text('Test Guard One'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('End trip'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('End trip'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // stop the running clock
  });

  testWidgets('deleting a lot warns that its guards are left without one (D-095)', (tester) async {
    await tester.pumpWidget(
      _app(
        const LotDetailScreen(id: 1),
        overrides: [
          lotProvider(1).overrideWith((ref) async => _lot(1, 'Test Lot A')),
          lotVehiclesProvider(1).overrideWith((ref) async => []),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Delete lot'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Delete lot'));
    await tester.pumpAndSettle();

    expect(find.text('Delete Test Lot A?'), findsOneWidget);
    expect(find.textContaining('Its guards are left without a lot'), findsOneWidget);
  });

  testWidgets('guards list shows each guard’s lot, or a No lot warning', (tester) async {
    await tester.pumpWidget(
      _app(
        const GuardsScreen(),
        overrides: [
          adminReposProvider.overrideWithValue(_FakeRepos()),
          allLotsProvider.overrideWith((ref) async => [_lot(1, 'Test Lot A')]),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DM2600007 · Test Lot A'), findsOneWidget);
    expect(find.text('DM2600008 · No lot'), findsOneWidget);
    expect(find.text('No lot'), findsOneWidget); // the badge, on the guard without a lot only
  });

  testWidgets('guard form needs a lot and offers active lots only', (tester) async {
    // A tall phone, so the whole form fits without scrolling.
    tester.view
      ..physicalSize = const Size(1080, 3600)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const GuardFormScreen(),
        overrides: [
          adminReposProvider.overrideWithValue(_FakeRepos()), // any server call would fail the test
          allLotsProvider.overrideWith((ref) async => [_lot(1, 'Test Lot A'), _lot(2, 'Old Lot', active: false)]),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final button = find.ancestor(of: find.text('Add guard'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Pick the guard’s parking lot.'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    expect(find.text('Test Lot A'), findsWidgets);
    expect(find.text('Old Lot (inactive)'), findsNothing); // inactive, and not this guard's lot
  });

  testWidgets('editing a guard keeps their deactivated lot until it is changed', (tester) async {
    await tester.pumpWidget(
      _app(
        const GuardFormScreen(id: 9),
        overrides: [
          adminReposProvider.overrideWithValue(_FakeRepos()),
          allLotsProvider.overrideWith((ref) async => [_lot(1, 'Test Lot A'), _lot(2, 'Old Lot', active: false)]),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit guard'), findsOneWidget);
    expect(find.text('Old Lot (inactive)'), findsOneWidget);
  });

  testWidgets('the detail of another admin shows their profile and sign-in state, with reset and deactivate', (tester) async {
    await tester.pumpWidget(
      _app(
        const AdminDetailScreen(id: 5),
        overrides: [
          adminAccountProvider(5).overrideWith((ref) async => _admin(5)),
          adminProfileProvider(5).overrideWith(
            (ref) async => _adminProfile(5, lockout: {'failedSignIns': 0, 'lockedUntilUtc': '2099-01-01T08:00:00Z'}),
          ),
          adminReposProvider.overrideWithValue(_FakeRepos()), // any server call would fail the test
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Other Admin'), findsOneWidget);
    expect(find.text('Last seen'), findsOneWidget);
    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Locked until 12:00'), findsOneWidget);
    expect(find.text('Trips ended'), findsWidgets); // activity row and the list heading
    expect(find.text('No trips ended yet.'), findsOneWidget);
    expect(find.text('Reset password'), findsOneWidget);
    expect(find.text('Deactivate'), findsOneWidget);
  });

  testWidgets('your own admin detail offers no reset or deactivate', (tester) async {
    await tester.pumpWidget(
      _app(
        const AdminDetailScreen(id: 1),
        overrides: [
          adminAccountProvider(1).overrideWith((ref) async => _admin(1)),
          adminProfileProvider(1).overrideWith((ref) async => _adminProfile(1)), // the API sends no lock-out for yourself
          adminReposProvider.overrideWithValue(_FakeRepos()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin User (you)'), findsOneWidget);
    expect(find.text('Last seen'), findsNothing);
    expect(find.text('Reset password'), findsNothing);
    expect(find.text('Deactivate'), findsNothing);
  });

  group('dark theme: text on white cards is readable (D-090)', () {
    testWidgets('lot card', (tester) async {
      final lot = Lot.fromJson({
        ..._lotA,
        'address': 'Test address',
        'contactName': 'Test Contact',
        'contactNumber': '+971500000009',
        'lotType': 'Open',
        'total': {'capacity': 10, 'occupied': 2, 'available': 8, 'isFull': false, 'isOverCapacity': false},
        'byType': <Object>[],
      });
      await tester.pumpWidget(_app(Scaffold(body: LotCard(lot: lot)), dark: true));
      await tester.pumpAndSettle();
      expect(find.text('8'), findsOneWidget);
      _expectReadableCards(tester);
    });

    testWidgets('settings', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(const SettingsScreen(), dark: true, overrides: [adminReposProvider.overrideWithValue(_FakeRepos())]),
      );
      await tester.pumpAndSettle();
      _expectReadableCards(tester);
    });

    testWidgets('admin detail, with the activity table', (tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          const AdminDetailScreen(id: 2),
          dark: true,
          overrides: [
            adminAccountProvider(2).overrideWith((ref) async => _admin(2)),
            adminProfileProvider(2).overrideWith((ref) async => _adminProfile(2)),
            adminReposProvider.overrideWithValue(_FakeRepos()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('This month'), findsOneWidget);
      _expectReadableCards(tester);
    });

    testWidgets('dashboard, also on a narrow phone', (tester) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(const DashboardScreen(), dark: true, overrides: [dashboardProvider.overrideWith((ref) async => _dashboard())]),
      );
      await tester.pumpAndSettle();
      _expectReadableCards(tester);
    });

    testWidgets('a running trip', (tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(const TripDetailScreen(id: 41), dark: true, overrides: [tripProvider(41).overrideWith((ref) async => _trip())]),
      );
      await tester.pumpAndSettle();
      _expectReadableCards(tester);
    });
  });

  group('Photo in add and edit forms (D-068)', () {
    test('saves nothing when unchanged, uploads a new photo, removes only a photo that exists', () async {
      final calls = <String>[];
      Future<void> upload(List<int> bytes) async => calls.add('upload ${bytes.length}');
      Future<void> remove() async => calls.add('remove');

      expect(await savePhotoChoice(null, hadPhoto: true, upload: upload, remove: remove), isNull);
      expect(await savePhotoChoice(const PhotoChoice.remove(), hadPhoto: false, upload: upload, remove: remove), isNull);
      expect(await savePhotoChoice(const PhotoChoice.photo([1, 2, 3]), hadPhoto: false, upload: upload, remove: remove), isNull);
      expect(await savePhotoChoice(const PhotoChoice.remove(), hadPhoto: true, upload: upload, remove: remove), isNull);
      expect(calls, ['upload 3', 'remove']);
    });

    test('a failed photo does not fail the save: it returns a message instead', () async {
      final message = await savePhotoChoice(
        const PhotoChoice.photo([1]),
        hadPhoto: false,
        upload: (_) async => throw const ApiException(code: 'VALIDATION_FAILED', title: 'Invalid', detail: 'Use a JPEG or PNG photo.'),
        remove: () async {},
      );
      expect(message, contains('Use a JPEG or PNG photo.'));
    });

    testWidgets('offers to add a photo when there is none, or it was removed', (tester) async {
      PhotoChoice? changed;
      Widget form(PhotoChoice? choice) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: FormPhoto(photoUrl: null, choice: choice, onChanged: (c) => changed = c)),
      );
      await tester.pumpWidget(form(null));
      expect(find.text('Add photo (optional)'), findsOneWidget);
      await tester.pumpWidget(form(const PhotoChoice.remove()));
      expect(find.text('Add photo (optional)'), findsOneWidget);

      // The sheet offers camera and gallery; no "Remove photo" without a photo.
      await tester.tap(find.text('Add photo (optional)'));
      await tester.pumpAndSettle();
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      expect(find.text('Remove photo'), findsNothing);
      expect(changed, isNull);
    });
  });

  group('Lot spaces card (D-085)', () {
    const lots = [
      LotFill(lotId: 1, name: 'North', occupied: 210, capacity: 200),
      LotFill(lotId: 2, name: 'East', occupied: 150, capacity: 200),
      LotFill(lotId: 3, name: 'West', occupied: 150, capacity: 150),
      LotFill(lotId: 4, name: 'Yard', occupied: 3, capacity: 0),
    ];
    Widget card({int? maxRows, VoidCallback? onSeeAll, ValueChanged<LotFill>? onTap}) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: LotSpacesCard(lots: lots, maxRows: maxRows, onSeeAll: onSeeAll, onTap: onTap),
        ),
      ),
    );

    testWidgets('shows counts only: totals, each lot with free spaces, full and over capacity, no percentages', (tester) async {
      LotFill? opened;
      await tester.pumpWidget(card(onTap: (lot) => opened = lot));

      // Totals count only lots with spaces: 510 of 550.
      expect(find.text('510'), findsOneWidget);
      expect(find.text('of 550 spaces occupied · 40 free'), findsOneWidget);
      expect(find.text('210 / 200'), findsOneWidget);
      expect(find.text('10 over'), findsOneWidget);
      expect(find.text('150 / 200'), findsOneWidget);
      expect(find.text('50 free'), findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      expect(find.text('3 parked'), findsOneWidget);
      expect(find.text('No spaces set'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      await tester.tap(find.text('West'));
      expect(opened?.lotId, 3);
    });

    testWidgets('shows only the first rows and offers the rest', (tester) async {
      var seeAll = 0;
      await tester.pumpWidget(card(maxRows: 2, onSeeAll: () => seeAll++));

      expect(find.text('North'), findsOneWidget);
      expect(find.text('East'), findsOneWidget);
      expect(find.text('West'), findsNothing);
      await tester.tap(find.text('See all 4 lots'));
      expect(seeAll, 1);
    });
  });
}
