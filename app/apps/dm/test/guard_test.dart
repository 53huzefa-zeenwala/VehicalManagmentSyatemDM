import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:dm/guard/features/home.dart';
import 'package:dm/guard/features/lots.dart';
import 'package:dm/guard/features/profile.dart';
import 'package:dm/guard/features/scan.dart';
import 'package:dm/guard/features/settings.dart';
import 'package:dm/guard/features/today.dart';
import 'package:dm/guard/features/trips.dart';
import 'package:dm/guard/features/vehicle.dart';
import 'package:dm/guard/state.dart';

/// A camera that only counts how often it is started and stopped.
class _FakeCamera extends MobileScannerPlatform {
  int starts = 0;
  int stops = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    starts++;
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(1080, 1920),
    );
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {}
}

class _FakeSession extends SessionController {
  _FakeSession(this.initial, {this.loginError, this.refreshed});

  final SessionState initial;
  final ApiException? loginError;

  /// What refreshMe() signs in as (e.g. the guard after an admin set their lot).
  final Me? refreshed;

  @override
  SessionState build() => initial;

  @override
  Future<void> login(String loginId, String password) async {
    if (loginError != null) {
      throw loginError!;
    }
  }

  @override
  Future<void> refreshMe() async {
    if (refreshed != null) {
      state = SignedIn(refreshed!);
    }
  }
}

// JSON shaped as the API returns it (API_DOCUMENTATION.md v2.0).
const _lotA = {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'};
const _lotB = {'id': 2, 'code': 'TEST-B', 'name': 'Test Lot B'};
const _guard = {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Guard One', 'photoUrl': null};
const _otherGuard = {'id': 8, 'loginId': 'DM2600002', 'fullName': 'Test Guard Two', 'photoUrl': null};
const _admin = {'id': 1, 'loginId': 'ADM2600001', 'fullName': 'Test Admin', 'photoUrl': null};
const _vehicleRef = {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'};
const _vehicleCard = {
  ..._vehicleRef,
  'brand': 'Toyota',
  'model': 'Camry',
  'colour': 'White',
  'photoUrl': null,
  'status': 'Available',
  'currentLot': _lotA,
};

const _me = Me(
  id: 7,
  loginId: 'DM2600001',
  role: UserRole.guard,
  fullName: 'Test Guard One',
  mobile: '+971500000011',
  lot: LotRef(id: 1, code: 'TEST-A', name: 'Test Lot A'),
);

const _meNoLot = Me(id: 7, loginId: 'DM2600001', role: UserRole.guard, fullName: 'Test Guard One', mobile: '+971500000011');

Map<String, Object?> _summary({
  int id = 42,
  bool open = true,
  bool overdue = false,
  bool byAdmin = false,
  Map<String, Object?> startedBy = _guard,
}) => {
  'id': id,
  'status': open ? 'Active' : 'Ended',
  'startedAtUtc': DateTime.now().toUtc().subtract(const Duration(hours: 2, minutes: 10)).toIso8601String(),
  'endedAtUtc': open ? null : DateTime.now().toUtc().toIso8601String(),
  'totalSeconds': open ? null : 7800,
  'isOverdue': overdue,
  'originLot': _lotB,
  'returnLot': open || byAdmin ? null : _lotA,
  'startedBy': startedBy,
  'endedBy': open ? null : (byAdmin ? _admin : _guard),
  'endedByAdmin': byAdmin,
  'vehicle': _vehicleRef,
};

VehicleLookup _lookup({
  String direction = 'Out',
  Map<String, Object?>? block,
  Map<String, Object?>? currentLot = _lotA,
  bool moves = false,
  Map<String, Object?>? space,
}) => VehicleLookup.fromJson({
  'vehicle': {..._vehicleCard, 'currentLot': direction == 'In' ? null : currentLot, 'status': direction == 'In' ? 'Active' : 'Available'},
  'direction': direction,
  'blockReason': block,
  'movesToYourLot': moves,
  'openTrip': direction == 'In' ? _summary(startedBy: _otherGuard) : null,
  'yourLot': _lotA,
  'space': space,
});

Map<String, Object?> _lot(Map<String, Object?> ref) => {
  ...ref,
  'address': 'Somewhere',
  'contactName': 'Test Contact',
  'contactNumber': '+971500000001',
  'opensAt': null,
  'closesAt': null,
  'lotType': 'Open',
  'isActive': true,
  'baselineOccupied': 0,
  'total': {'capacity': 30, 'occupied': 10, 'available': 20, 'isFull': false, 'isOverCapacity': false},
  'byType': <Object>[],
  'rowVersion': 'AAAAAAAAB9E=',
};

/// Pumps [home] signed in as [me], inside a router so push/go work.
Future<void> _pump(WidgetTester tester, Widget home, {Me me = _me, List<Override> overrides = const []}) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(body: home)),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(path: 'scan-out', builder: (_, _) => const Scaffold(body: Text('out scanner'))),
          GoRoute(path: 'scan-in', builder: (_, _) => const Scaffold(body: Text('in scanner'))),
          GoRoute(path: 'out', builder: (_, _) => const Scaffold(body: Text('vehicles out'))),
          GoRoute(path: 'lot', builder: (_, _) => const Scaffold(body: Text('lot detail'))),
          GoRoute(path: 'today', builder: (_, _) => const Scaffold(body: Text('today'))),
        ],
      ),
      GoRoute(path: '/settings/password', builder: (_, _) => const Scaffold(body: Text('change password'))),
      GoRoute(path: '/vehicle', builder: (_, state) => VehicleScreen(args: state.extra! as VehicleArgs)),
      GoRoute(path: '/trips/:id', builder: (_, state) => Scaffold(body: Text('trip ${state.pathParameters['id']}'))),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWith(() => _FakeSession(SignedIn(me))), ...overrides],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Removes the tree so per-second timers stop before the test ends.
Future<void> _unmount(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  for (final (name, theme) in [('light', AppTheme.light()), ('dark', AppTheme.dark())]) {
    testWidgets('$name: the text in the sign-in fields is in the middle of the field', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionProvider.overrideWith(() => _FakeSession(const SignedOut()))],
          child: MaterialApp(
            theme: theme,
            // A phone set to small text, where the text sat furthest from the middle.
            builder: (_, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: .85, child: child!),
            home: const LoginScreen(),
          ),
        ),
      );
      for (final key in const [Key('loginId'), Key('password')]) {
        final field = find.byKey(key);
        await tester.enterText(field, 'DM2600001');
        await tester.pumpAndSettle();
        final text = tester.getCenter(find.descendant(of: field, matching: find.byType(EditableText))).dy;
        expect(text, moreOrLessEquals(tester.getCenter(field).dy, epsilon: .5), reason: '$key');
      }
    });
  }

  testWidgets('the scan camera starts again each time the phone is unlocked', (tester) async {
    final real = MobileScannerPlatform.instance;
    final camera = _FakeCamera();
    MobileScannerPlatform.instance = camera;
    addTearDown(() => MobileScannerPlatform.instance = real);
    final router = GoRouter(
      initialLocation: '/home/scan-out',
      routes: [
        GoRoute(path: '/home/scan-out', builder: (_, _) => const ScanScreen(direction: ScanDirection.goingOut)),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(() => _FakeSession(const SignedIn(_me)))],
        child: MaterialApp.router(theme: AppTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(camera.starts, 1);

    // Locking goes through these states one by one; the camera has stopped before the last ones arrive.
    for (var lock = 1; lock <= 2; lock++) {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(camera.stops, lock);
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(seconds: 5));
      expect(camera.starts, lock + 1);
      expect(find.textContaining('Camera access is off'), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('login asks for the Staff ID and password before calling the server', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRoleProvider.overrideWith((ref) => UserRole.guard),
          sessionProvider.overrideWith(() => _FakeSession(const SignedOut())),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('signIn')));
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pump();

    expect(find.text('Enter your Staff ID.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('login shows the server message for a wrong password', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRoleProvider.overrideWith((ref) => UserRole.guard),
          sessionProvider.overrideWith(
            () => _FakeSession(
              const SignedOut(),
              loginError: const ApiException(
                status: 401,
                code: 'INVALID_CREDENTIALS',
                title: 'Sign-in failed',
                detail: 'The ID or password is incorrect.',
              ),
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );

    await tester.enterText(find.byKey(const Key('loginId')), 'DM2600001');
    await tester.enterText(find.byKey(const Key('password')), 'wrong-password');
    await tester.ensureVisible(find.byKey(const Key('signIn')));
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pump();
    await tester.pump();

    expect(find.text('The ID or password is incorrect.'), findsOneWidget);
  });

  testWidgets('G-00: Home is the action tiles (D-090), with the last action confirmed above them', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final now = DateTime.now().toUtc();
    await _pump(
      tester,
      const HomeScreen(),
      overrides: [
        lastActionProvider.overrideWith((ref) => LastAction(started: false, registration: 'TEST-1001', atUtc: now)),
      ],
    );

    expect(find.text('Action'), findsOneWidget);
    expect(find.textContaining('Trip ended · TEST-1001'), findsOneWidget);
    for (final tile in ['Vehicle out', 'Vehicle in', 'Report', 'Your lot', 'Today']) {
      expect(find.text(tile), findsOneWidget);
      final tileColor = tester.widget<Material>(find.ancestor(of: find.text(tile), matching: find.byType(Material)).first).color;
      // Only Vehicle out is yellow (D-094).
      expect(tileColor, tile == 'Vehicle out' ? DmColors.light.accent : DmColors.light.surface, reason: tile);
    }
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('vehicles out'), findsOneWidget);
  });

  testWidgets('G-00: the Your lot and Today tiles open their screens', (tester) async {
    // A phone screen (360 × 800), where all the tiles fit.
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _pump(tester, const HomeScreen());
    await tester.tap(find.text('Your lot'));
    await tester.pumpAndSettle();
    expect(find.text('lot detail'), findsOneWidget);

    await _pump(tester, const HomeScreen());
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('today'), findsOneWidget);
  });

  testWidgets("Today: today's Outs (still out, back, ended by admin), then Ins (D-078, D-090)", (tester) async {
    await _pump(
      tester,
      const TodayScreen(),
      overrides: [
        myTripsProvider.overrideWith(
          (ref) async => GuardTrips.fromJson({
            'open': [_summary(id: 43)],
            'outToday': [_summary(id: 43), _summary(id: 45, open: false), _summary(id: 46, open: false, byAdmin: true)],
            'inToday': [_summary(id: 44, open: false, startedBy: _otherGuard)],
          }),
        ),
      ],
    );
    await tester.pump();

    expect(find.text('Out · 3'), findsOneWidget);
    expect(find.text('In · 1'), findsOneWidget);
    expect(find.widgetWithText(StatusBadge, 'Out'), findsOneWidget); // still out
    expect(find.widgetWithText(StatusBadge, 'Back'), findsNWidgets(2)); // sent out today, already back
    expect(find.textContaining('ended by admin'), findsOneWidget);
    expect(find.textContaining('at Test Lot A'), findsNothing);

    await tester.tap(find.text('In · 1'));
    await tester.pump();
    expect(find.widgetWithText(StatusBadge, 'In'), findsOneWidget);
    await tester.tap(find.textContaining('at Test Lot A'));
    await tester.pumpAndSettle();
    expect(find.text('trip 44'), findsOneWidget);
  });

  testWidgets('Today: nothing yet says so', (tester) async {
    await _pump(
      tester,
      const TodayScreen(),
      overrides: [
        myTripsProvider.overrideWith(
          (ref) async => GuardTrips.fromJson({'open': <Object>[], 'outToday': <Object>[], 'inToday': <Object>[]}),
        ),
      ],
    );
    await tester.pump();

    expect(find.text('Nothing sent out today'), findsOneWidget);
  });

  testWidgets('G-00: Vehicle out and Vehicle in on Home open their own scanner (D-093)', (tester) async {
    for (final (tile, scanner) in [('Vehicle out', 'out scanner'), ('Vehicle in', 'in scanner')]) {
      await _pump(tester, const HomeScreen());
      await tester.tap(find.text(tile));
      await tester.pumpAndSettle();
      expect(find.text(scanner), findsOneWidget);
    }
  });

  group('G-01: the scanner only takes vehicles going its way (D-093)', () {
    /// Types a registration number on the [direction] scanner; the server says the vehicle can only go [found].
    Future<void> type(WidgetTester tester, ScanDirection direction, {required String found}) async {
      final real = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = _FakeCamera();
      addTearDown(() => MobileScannerPlatform.instance = real);
      // The vibration when a vehicle opens.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final router = GoRouter(
        initialLocation: scanPath(direction),
        routes: [
          GoRoute(path: scanPath(direction), builder: (_, _) => ScanScreen(direction: direction)),
          GoRoute(path: '/vehicle', builder: (_, state) => VehicleScreen(args: state.extra! as VehicleArgs)),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(() => _FakeSession(const SignedIn(_me))),
            reposProvider.overrideWithValue(_Repos(onLookup: (_) => _lookup(direction: found))),
          ],
          child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Type registration number'));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), 'TEST-1001');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    testWidgets('Vehicle out opens a vehicle going out', (tester) async {
      await type(tester, ScanDirection.goingOut, found: 'Out');
      expect(find.text('Start trip'), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('Vehicle in opens a vehicle coming in', (tester) async {
      await type(tester, ScanDirection.comingIn, found: 'In');
      expect(find.text('End trip'), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('Vehicle out refuses a vehicle that is already out', (tester) async {
      await type(tester, ScanDirection.goingOut, found: 'In');
      expect(find.text('TEST-1001 is already out. Use Vehicle in to bring it in.'), findsOneWidget);
      expect(find.text('End trip'), findsNothing);
      expect(find.text('Scan a vehicle going out'), findsOneWidget); // still on the scanner
      await _unmount(tester);
    });

    testWidgets("Vehicle in refuses a vehicle that isn't out", (tester) async {
      await type(tester, ScanDirection.comingIn, found: 'Out');
      expect(find.text("TEST-1001 isn't out. Use Vehicle out to send it out."), findsOneWidget);
      expect(find.text('Start trip'), findsNothing);
      expect(find.text('Scan a vehicle coming in'), findsOneWidget);
      await _unmount(tester);
    });
  });

  testWidgets('G-00: a guard with no lot sees why on Home, with no Out or In button', (tester) async {
    await _pump(
      tester,
      const HomeScreen(),
      me: _meNoLot,
    );
    await tester.pump();

    expect(find.text('No lot set for you yet'), findsOneWidget);
    expect(find.text('Vehicle out'), findsNothing);
    expect(find.text('Vehicle in'), findsNothing);
  });

  testWidgets('G-01b: a guard with no lot is asked to get one, and Check again picks it up', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(() => _FakeSession(const SignedIn(_meNoLot), refreshed: _meNoLot))],
        child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: ScanScreen(direction: ScanDirection.goingOut))),
      ),
    );
    await tester.pump();

    expect(find.text('No lot set for you yet'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    await tester.tap(find.text('Check again'));
    await tester.pump();
    expect(find.text('No lot set for you yet'), findsOneWidget); // still none
  });

  testWidgets('G-02: a vehicle at your lot goes out with Start trip, no signature (D-086)', (tester) async {
    final started = <String?>[];
    await _pump(
      tester,
      VehicleScreen(args: VehicleArgs(lookup: _lookup(), scan: const ScanResult.qr('t'))),
      overrides: [reposProvider.overrideWithValue(_Repos(onStart: started.add))],
    );

    expect(find.text('Out'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Test Lot A'), findsOneWidget); // parked at
    expect(find.textContaining('not yours'), findsNothing);
    expect(find.text('Scan a different vehicle'), findsOneWidget);

    await tester.tap(find.text('Start trip'));
    await tester.pumpAndSettle();
    expect(started, ['t']);
    expect(find.text('home'), findsOneWidget); // D-076: Home confirms it
  });

  testWidgets('G-02b: a vehicle recorded at another lot says it moves to yours first', (tester) async {
    await _pump(
      tester,
      VehicleScreen(args: VehicleArgs(lookup: _lookup(currentLot: _lotB, moves: true), scan: const ScanResult.qr('t'))),
    );

    expect(
      find.text('Recorded at Test Lot B, not yours. Starting moves it to Test Lot A first, and that move is logged.'),
      findsOneWidget,
    );
    expect(find.text('Start trip'), findsOneWidget);
  });

  testWidgets('G-02c: a vehicle under maintenance cannot go out', (tester) async {
    await _pump(
      tester,
      VehicleScreen(
        args: VehicleArgs(
          lookup: _lookup(
            block: {
              'code': 'VEHICLE_NOT_AVAILABLE',
              'message': 'TEST-1001 is under maintenance. Only an admin can change its status.',
            },
          ),
          scan: const ScanResult.qr('t'),
        ),
      ),
    );

    expect(find.text('TEST-1001 is under maintenance. Only an admin can change its status.'), findsOneWidget);
    expect(find.text('Start trip'), findsNothing);
    expect(find.text('Scan another vehicle'), findsOneWidget);
  });

  testWidgets('G-04: a vehicle on a trip comes in: open trip, free spaces, End trip', (tester) async {
    final ended = <int>[];
    await _pump(
      tester,
      VehicleScreen(
        args: VehicleArgs(
          lookup: _lookup(
            direction: 'In',
            space: {'vehicleTypeId': 1, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': 15, 'baselineOccupied': 0, 'occupied': 3, 'available': 12},
          ),
          scan: const ScanResult.qr('t'),
        ),
      ),
      overrides: [reposProvider.overrideWithValue(_Repos(onEnd: ended.add))],
    );

    expect(find.text('In'), findsOneWidget);
    expect(find.text('On trip'), findsOneWidget);
    expect(find.text('Open trip'), findsOneWidget);
    expect(find.text('2h 10m out'), findsOneWidget);
    expect(find.text('Test Guard Two'), findsOneWidget); // started by another guard: any guard can end it
    expect(find.text('Test Lot A (your lot)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Test Lot A: 12 test sedan spaces free'), 200);

    await tester.tap(find.text('End trip'));
    await tester.pumpAndSettle();
    expect(ended, [42]);
    expect(find.text('home'), findsOneWidget); // D-076: Home confirms it
  });

  testWidgets('G-05: Report lists what is still out, overdue marked (D-090, D-094)', (tester) async {
    await _pump(
      tester,
      const TripsScreen(),
      overrides: [
        myTripsProvider.overrideWith(
          (ref) async => GuardTrips.fromJson({
            'open': [_summary(overdue: true)],
            'outToday': [_summary(id: 43, open: false)],
            'inToday': <Object>[],
          }),
        ),
      ],
    );

    expect(find.text('Report'), findsOneWidget);
    expect(find.textContaining('1 out'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.textContaining('from Test Lot B'), findsOneWidget);
    expect(find.textContaining('at Test Lot A'), findsNothing); // back already: on Today, not here

    await tester.tap(find.textContaining('from Test Lot B'));
    await tester.pumpAndSettle();
    expect(find.text('trip 42'), findsOneWidget);
  });

  group('G-05: Vehicle in (D-092)', () {
    Future<void> pumpOut(WidgetTester tester, _Repos repos, {VoidCallback? onLoad}) async {
      // A small phone screen (360 × 800): the row and its button must fit.
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await _pump(
        tester,
        const TripsScreen(),
        overrides: [
          reposProvider.overrideWithValue(repos),
          myTripsProvider.overrideWith((ref) async {
            onLoad?.call();
            return GuardTrips.fromJson({
              'open': [_summary(overdue: true)],
              'outToday': <Object>[],
              'inToday': <Object>[],
            });
          }),
        ],
      );
    }

    testWidgets('opens the vehicle without a scan; End trip brings it in', (tester) async {
      final lookedUp = <String?>[];
      final ended = <int>[];
      await pumpOut(
        tester,
        _Repos(
          onEnd: ended.add,
          onLookup: (registration) {
            lookedUp.add(registration);
            return _lookup(direction: 'In');
          },
        ),
      );

      await tester.tap(find.text('Vehicle in'));
      await tester.pumpAndSettle();
      expect(lookedUp, ['TEST-1001']);
      expect(find.text('Open trip'), findsOneWidget);
      expect(ended, isEmpty); // nothing ends before End trip

      await tester.tap(find.text('End trip'));
      await tester.pumpAndSettle();
      expect(ended, [42]);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('a vehicle that came back meanwhile: says so, reloads the list, never offers Start trip', (tester) async {
      var loads = 0;
      await pumpOut(tester, _Repos(onLookup: (_) => _lookup()), onLoad: () => loads++);
      expect(loads, 1);

      await tester.tap(find.text('Vehicle in'));
      await tester.pumpAndSettle();
      expect(find.text('TEST-1001 is already back in.'), findsOneWidget);
      expect(find.text('Start trip'), findsNothing);
      expect(loads, 2);
    });

    testWidgets("a refusal shows the server's message and stays on the list", (tester) async {
      await pumpOut(
        tester,
        _Repos(
          onLookup: (_) =>
              throw const ApiException(status: 409, code: 'GUARD_HAS_NO_LOT', title: 'No lot', detail: 'Ask an admin to set your lot.'),
        ),
      );

      await tester.tap(find.text('Vehicle in'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ask an admin to set your lot.'), findsOneWidget);
      expect(find.text('Report'), findsOneWidget);
    });
  });

  testWidgets('G-06a: lot detail shows a bar per type with the vehicles parked there', (tester) async {
    await _pump(
      tester,
      const LotDetailScreen(),
      overrides: [
        lotsProvider.overrideWith(
          (ref) async => [
            Lot.fromJson(_lot(_lotB)),
            Lot.fromJson({
              ..._lot(_lotA),
              'byType': [
                {'vehicleTypeId': 1, 'type': 'Test Sedan', 'category': 'Test Car', 'capacity': 5, 'baselineOccupied': 0, 'occupied': 1, 'available': 4},
              ],
            }),
          ],
        ),
        lotVehiclesProvider(1).overrideWith(
          (ref) async => [
            LotVehicle.fromJson({..._vehicleCard, 'vehicleTypeId': 1, 'status': 'Available'}),
          ],
        ),
      ],
    );
    await tester.pump();

    expect(find.text('Your lot'), findsOneWidget);
    expect(find.text('Test Lot A'), findsOneWidget);
    expect(find.text('Test Lot B'), findsNothing); // only your lot (D-076)
    expect(find.text('free of 30'), findsOneWidget);
    expect(find.text('Test Sedan'), findsOneWidget);
    expect(find.text('1 / 5'), findsOneWidget);
    expect(find.text('TEST-1001'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing); // guards have no vehicle page
  });

  testWidgets('G-06: a guard with no lot is told why', (tester) async {
    await _pump(tester, const LotDetailScreen(), me: _meNoLot);

    expect(find.text('No lot set for you yet'), findsOneWidget);
  });

  testWidgets('G-07: profile header, lot and activity', (tester) async {
    await _pump(
      tester,
      const ProfileScreen(),
      overrides: [
        myProfileProvider.overrideWith(
          (ref) async => Profile.fromJson({
            'id': 7,
            'loginId': 'DM2600001',
            'role': 'Guard',
            'fullName': 'Test Guard One',
            'mobile': '+971500000011',
            'email': null,
            'photoUrl': null,
            'lot': _lotA,
            'isActive': true,
            'memberSinceUtc': '2026-11-01T08:00:00Z',
            'lastSeenAtUtc': '2026-12-05T06:00:00Z',
            'appVersion': '2.0.0',
            'lockout': null,
            'thisMonth': {'started': 3, 'ended': 2},
            'allTime': {'started': 12, 'ended': 10},
            'recentTrips': <Object>[],
          }),
        ),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('Guard · DM2600001'), findsOneWidget);
    expect(find.text('Test Lot A'), findsOneWidget);
    expect(find.text('Trips started'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Last seen'), findsNothing); // it's you, now
  });

  testWidgets('G-08: Settings has the theme, change password and log out (D-090)', (tester) async {
    await _pump(tester, const SettingsScreen());

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    expect(find.text('change password'), findsOneWidget);
  });

  testWidgets('trip detail shows who ended it and why, and no signature even on an older trip (D-086)', (tester) async {
    final trip = TripDetail.fromJson({
      ..._summary(id: 44, open: false, byAdmin: true),
      'nextReminderAtUtc': null,
      'movedToOrigin': false,
      'movedFromLot': null,
      'vehicle': _vehicleCard,
      'signatureUrl': '/api/v1/files/signatures/old.png',
      'endNote': 'Left at the workshop',
      'warnings': <Object>[],
      'reminders': <Object>[],
    });
    await _pump(
      tester,
      const TripDetailScreen(id: 44),
      overrides: [tripDetailProvider(44).overrideWith((ref) async => trip)],
    );

    expect(find.text('Test Admin (admin)'), findsOneWidget);
    expect(find.text('Left at the workshop'), findsOneWidget);
    expect(find.text('Not at a lot'), findsOneWidget);
    expect(find.text('Signature'), findsNothing);
    await _unmount(tester);
  });
}

/// Only what looking up, Start and End trip need; anything else fails the test.
class _Repos implements Repos {
  _Repos({this.onStart, this.onEnd, this.onLookup});

  final void Function(String? qr)? onStart;
  final void Function(int tripId)? onEnd;
  final VehicleLookup Function(String? registration)? onLookup;

  @override
  Future<VehicleLookup> lookupVehicle({String? qr, String? registration}) async => onLookup!(registration);

  @override
  Future<TripDetail> startTrip({String? vehicleQrToken, String? vehicleRegistration}) async {
    onStart!(vehicleQrToken);
    return _trip(43, open: true);
  }

  @override
  Future<TripDetail> endTrip(int tripId) async {
    onEnd!(tripId);
    return _trip(tripId, open: false);
  }

  TripDetail _trip(int tripId, {required bool open}) => TripDetail.fromJson({
    ..._summary(id: tripId, open: open),
    'nextReminderAtUtc': null,
    'movedToOrigin': false,
    'movedFromLot': null,
    'vehicle': {..._vehicleCard, 'currentLot': _lotA},
    'signatureUrl': null,
    'endNote': null,
    'warnings': <Object>[],
    'reminders': <Object>[],
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}
