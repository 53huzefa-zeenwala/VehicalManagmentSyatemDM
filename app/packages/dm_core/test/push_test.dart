import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeClient implements PushClient {
  final refresh = StreamController<String>.broadcast();
  final opened = StreamController<PushNotice>.broadcast();
  String? token = 'token-1';
  Completer<void>? tokenGate;
  PushNotice? initial;
  int deleted = 0;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<String?> getToken() async {
    await tokenGate?.future;
    return token;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Future<void> deleteToken() async => deleted++;

  @override
  Stream<PushNotice> get onForeground => const Stream.empty();

  @override
  Stream<PushNotice> get onOpened => opened.stream;

  @override
  Future<PushNotice?> initialNotice() async => initial;
}

class _FakeRepos implements Repos {
  final registered = <String>[];
  final removed = <String>[];
  final read = <int>[];
  bool failRegister = false;
  bool hangRemove = false;

  @override
  Future<void> registerPushToken(String token) async {
    if (failRegister) {
      throw const ApiException(code: ApiException.networkUnavailable, title: 'No connection', detail: 'offline');
    }
    registered.add(token);
  }

  @override
  Future<void> removePushToken(String token) async {
    if (hangRemove) {
      await Completer<void>().future; // never answers (no signal)
    }
    removed.add(token);
  }

  @override
  Future<void> markNotificationRead(int id) async => read.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSession extends SessionController {
  _FakeSession(this.initial);

  final SessionState initial;

  @override
  SessionState build() => initial;

  void set(SessionState next) => state = next;
}

const _me = Me(id: 7, loginId: 'S007', role: UserRole.guard, fullName: 'Test Guard', mobile: '500000000');

void main() {
  late _FakeClient client;
  late _FakeRepos repos;
  late ProviderContainer container;

  setUp(() {
    client = _FakeClient();
    repos = _FakeRepos();
    container = ProviderContainer(
      overrides: [pushClientProvider.overrideWithValue(client), reposProvider.overrideWithValue(repos)],
    );
  });

  tearDown(() => container.dispose());

  test('registers the token after sign-in and again when Firebase replaces it', () async {
    final push = container.read(pushRegistrationProvider);
    await push.register();
    client.refresh.add('token-2');
    await Future<void>.delayed(Duration.zero);

    expect(repos.registered, ['token-1', 'token-2']);
  });

  test('sign-out removes the last registered token on the server and on the phone', () async {
    final push = container.read(pushRegistrationProvider);
    await push.register();
    await push.unregister();
    client.refresh.add('token-3'); // after sign-out, a new token is not registered
    await Future<void>.delayed(Duration.zero);

    expect(repos.removed, ['token-1']);
    expect(client.deleted, 1);
    expect(repos.registered, ['token-1']);
  });

  test('a session the server ended only drops the phone token', () async {
    final push = container.read(pushRegistrationProvider);
    await push.register();
    await push.unregister(server: false);

    expect(repos.registered, ['token-1']);
    expect(repos.removed, isEmpty);
    expect(client.deleted, 1);
  });

  test('failing to register never throws', () async {
    final push = container.read(pushRegistrationProvider);
    repos.failRegister = true;
    await push.register(); // offline: no exception

    expect(repos.registered, isEmpty);
  });

  test('signing out while registration is still waiting on Firebase does not link the phone again', () async {
    final push = container.read(pushRegistrationProvider);
    client.tokenGate = Completer<void>();
    final registering = push.register();
    await push.unregister(server: false);
    client.tokenGate!.complete();
    await registering;
    client.refresh.add('token-2');
    await Future<void>.delayed(Duration.zero);

    expect(repos.registered, isEmpty);
  });

  test('signing out offline does not wait for the server longer than the limit', () {
    fakeAsync((async) {
      // Built inside the fake zone, so their streams and futures run on its clock.
      final client = _FakeClient();
      final repos = _FakeRepos();
      final local = ProviderContainer(
        overrides: [pushClientProvider.overrideWithValue(client), reposProvider.overrideWithValue(repos)],
      );
      addTearDown(local.dispose);
      final push = local.read(pushRegistrationProvider);
      unawaited(push.register());
      async.flushMicrotasks();
      repos.hangRemove = true;
      var done = false;
      unawaited(push.unregister().then((_) => done = true));
      async.elapse(PushRegistration.serverTimeout - const Duration(milliseconds: 1));
      expect(done, isFalse);
      async.elapse(const Duration(milliseconds: 2));

      expect(done, isTrue);
      expect(client.deleted, 1);
    });
  });

  group('PushListener', () {
    late _FakeSession session;
    late List<PushNotice> openedNotices;

    Future<void> pump(WidgetTester tester, SessionState initial) async {
      session = _FakeSession(initial);
      openedNotices = [];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pushClientProvider.overrideWithValue(client),
            reposProvider.overrideWithValue(repos),
            sessionProvider.overrideWith(() => session),
          ],
          child: MaterialApp(
            home: PushListener(onOpen: (_, notice) => openedNotices.add(notice), child: const SizedBox()),
          ),
        ),
      );
    }

    const forMe = PushNotice(title: 'Trip', body: '', notificationId: 11, userId: 7, targetType: 'Trip', targetId: 3);

    testWidgets('a tapped notice opens its screen and is marked read', (tester) async {
      await pump(tester, const SignedIn(_me));
      client.opened.add(forMe);
      await tester.pump();

      expect(openedNotices.single.targetId, 3);
      expect(repos.read, [11]);
    });

    testWidgets('a notice sent to someone else who used this phone is ignored', (tester) async {
      await pump(tester, const SignedIn(_me));
      client.opened.add(const PushNotice(title: 'Trip', body: '', notificationId: 12, userId: 8, targetType: 'Trip', targetId: 4));
      await tester.pump();

      expect(openedNotices, isEmpty);
      expect(repos.read, isEmpty);
    });

    testWidgets('a notice that started the app opens after sign-in', (tester) async {
      client.initial = forMe;
      await pump(tester, const SignedOut());
      await tester.pump();
      expect(openedNotices, isEmpty);

      session.set(const SignedIn(_me));
      await tester.pump();
      await tester.pump();

      expect(openedNotices.single.targetId, 3);
    });
  });
}
