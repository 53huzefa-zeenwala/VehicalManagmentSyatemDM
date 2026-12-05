import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:staff/features/emergency_request.dart';
import 'package:staff/state.dart';

class _FakeSession extends SessionController {
  @override
  SessionState build() => const SignedIn(_me);

  @override
  Future<void> refreshMe() async {}
}

class _FakeRepos implements Repos {
  ApiException? failWith;
  TripDetail? activeAfterRefresh;
  final sent = <(int, TripRequestKind, String)>[];

  @override
  Future<TripDetail> sendTripRequest(int tripId, {required TripRequestKind kind, required String reason}) async {
    if (failWith != null) {
      throw failWith!;
    }
    sent.add((tripId, kind, reason));
    return _trip(withOpenRequest: true);
  }

  bool offline = false;

  @override
  Future<TripDetail?> activeTrip() async {
    if (offline) {
      throw const ApiException(status: 0, code: 'NETWORK', title: 'No connection', detail: 'Check the connection.');
    }
    return activeAfterRefresh;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _me = Me(id: 7, loginId: 'DM2600001', role: UserRole.staff, fullName: 'Test Driver One', mobile: '+971500000011');

TripDetail _trip({bool withOpenRequest = false}) => TripDetail.fromJson({
  'id': 42,
  'status': 'Active',
  'startedAtUtc': DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
  'originLot': {'id': 1, 'code': 'TEST-A', 'name': 'Test Lot A'},
  'destination': {'locationId': 5, 'area': 'Test Downtown', 'location': 'Test Mall Entrance'},
  'currentStaff': {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Driver One'},
  'currentVehicle': {
    'id': 3,
    'registrationNumber': 'TEST-1001',
    'category': 'Test Car',
    'type': 'Test Sedan',
    'brand': 'Toyota',
    'model': 'Camry',
    'colour': 'White',
    'status': 'Active',
  },
  'segments': <Object>[],
  'requests': [
    if (withOpenRequest)
      {
        'id': 9,
        'tripId': 42,
        'kind': 'ChangeDriver',
        'reason': 'Feeling unwell',
        'status': 'Open',
        'requestedBy': {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Driver One'},
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'vehicle': {'id': 3, 'registrationNumber': 'TEST-1001', 'category': 'Test Car', 'type': 'Test Sedan'},
        'driver': {'id': 7, 'loginId': 'DM2600001', 'fullName': 'Test Driver One'},
      },
  ],
});

void main() {
  late _FakeRepos repos;
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, TripDetail trip) async {
    repos = _FakeRepos()..activeAfterRefresh = trip; // what the trip loads as
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, _) => Scaffold(
            body: Center(
              child: TextButton(onPressed: () => context.push('/trip/request'), child: const Text('Open request')),
            ),
          ),
        ),
        GoRoute(path: '/trip/request', builder: (_, _) => const EmergencyRequestScreen()),
      ],
    );
    container = ProviderContainer(
      overrides: [
        reposProvider.overrideWithValue(repos),
        sessionProvider.overrideWith(_FakeSession.new),
        lotsProvider.overrideWith((ref) async => const <Lot>[]),
        transferTasksProvider.overrideWith((ref) async => const TransferTasks(awaitingDeparture: [], inTransit: [])),
      ],
    );
    addTearDown(container.dispose);
    await container.read(activeTripProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      ),
    );
    await tester.tap(find.text('Open request'));
    await tester.pumpAndSettle();
  }

  Future<void> fillAndSend(WidgetTester tester) async {
    await tester.tap(find.text('Change driver'));
    await tester.enterText(find.byType(TextField), '  Feeling unwell ');
    await tester.pump();
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
  }

  testWidgets('sends the chosen request with its reason and shows it as waiting', (tester) async {
    await pump(tester, _trip());
    expect(tester.widget<BusyButton>(find.byType(BusyButton)).onPressed, isNull); // nothing chosen yet

    await fillAndSend(tester);

    expect(repos.sent, [(42, TripRequestKind.changeDriver, 'Feeling unwell')]);
    expect(find.text('Open request'), findsOneWidget); // back on the trip
    expect(container.read(activeTripProvider).value!.openRequest!.id, 9);
  });

  testWidgets('a request already waiting is shown instead of the form', (tester) async {
    await pump(tester, _trip(withOpenRequest: true));

    expect(find.text('Request sent'), findsOneWidget);
    expect(find.text('Waiting for an admin'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
  });

  testWidgets('a failed reload keeps the running trip on screen', (tester) async {
    await pump(tester, _trip());
    repos.offline = true; // e.g. a push arrives with no signal

    await container.read(activeTripProvider.notifier).refresh();

    expect(container.read(activeTripProvider).value!.id, 42);
  });

  testWidgets('a trip an admin already closed is reloaded and the driver is taken home', (tester) async {
    await pump(tester, _trip());
    repos.activeAfterRefresh = null; // an admin ended it meanwhile
    repos.failWith = const ApiException(
      status: 409,
      code: 'TRIP_NOT_ACTIVE',
      title: 'Trip already closed',
      detail: 'This trip has already ended or been cancelled.',
    );

    await fillAndSend(tester);

    expect(find.text('Open request'), findsOneWidget);
    expect(find.text('This trip has already ended or been cancelled.'), findsOneWidget);
    expect(container.read(activeTripProvider).value, isNull);
  });
}
