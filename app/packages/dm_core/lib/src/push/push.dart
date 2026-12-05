import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../config/error_reporting.dart';
import '../net/api_exception.dart';
import '../repos/repos.dart';
import '../screens/notifications_screen.dart';

/// A push notification the phone received (D-061): the in-app notification it was made from, and what it opens.
class PushNotice {
  const PushNotice({
    required this.title,
    required this.body,
    this.notificationId,
    this.userId,
    this.targetType,
    this.targetId,
  });

  factory PushNotice.fromMessage(RemoteMessage message) {
    final data = message.data;
    return PushNotice(
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
      notificationId: int.tryParse('${data['notificationId']}'),
      userId: int.tryParse('${data['userId']}'),
      targetType: data['targetType'] as String?,
      targetId: int.tryParse('${data['targetId']}'),
    );
  }

  final String title;
  final String body;
  final int? notificationId;

  /// Who it was sent to: a phone can be shared, so a tapped notice is only opened for that person.
  final int? userId;

  /// "Trip", "Transfer" or "Request"; null when it opens nothing.
  final String? targetType;
  final int? targetId;
}

/// The phone side of push. [FirebasePushClient] in the apps; [NoPushClient] in tests and before Firebase starts.
abstract interface class PushClient {
  /// Asks to show notifications (Android 13+); false when the person said no.
  Future<bool> requestPermission();

  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  /// Makes the current token stop working (sign-out), so this phone gets nothing more for this person.
  Future<void> deleteToken();

  /// Received while the app is open (the system shows nothing then).
  Stream<PushNotice> get onForeground;

  /// Tapped in the notification bar while the app was in the background.
  Stream<PushNotice> get onOpened;

  /// Tapped while the app was closed: the notification that started it.
  Future<PushNotice?> initialNotice();
}

final class NoPushClient implements PushClient {
  const NoPushClient();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<PushNotice> get onForeground => const Stream.empty();

  @override
  Stream<PushNotice> get onOpened => const Stream.empty();

  @override
  Future<PushNotice?> initialNotice() async => null;
}

/// Uses FCM registration tokens. firebase_messaging 17 marks them deprecated in favour of Firebase installation IDs
/// (`register` / `onRegistered`), which are very new on both the app and server SDKs; tokens are still fully
/// supported, so they stay until the ID-based sending has proven itself (D-061).
final class FirebasePushClient implements PushClient {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<PushNotice> get onForeground => FirebaseMessaging.onMessage.map(PushNotice.fromMessage);

  @override
  Stream<PushNotice> get onOpened => FirebaseMessaging.onMessageOpenedApp.map(PushNotice.fromMessage);

  @override
  Future<PushNotice?> initialNotice() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : PushNotice.fromMessage(message);
  }
}

/// Overridden with [FirebasePushClient] in the apps' `main`.
final pushClientProvider = Provider<PushClient>((ref) => const NoPushClient());

final pushRegistrationProvider = Provider<PushRegistration>((ref) {
  final registration = PushRegistration(ref);
  ref.onDispose(registration._dispose);
  return registration;
});

/// Links this phone to the signed-in person on the server (D-061): after sign-in, whenever Firebase issues a new
/// token, and removed again at sign-out. Failures never block sign-in or sign-out: the in-app list still works.
class PushRegistration {
  PushRegistration(this._ref);

  /// How long sign-out waits for the server to forget this phone; the token is deleted on the phone anyway.
  static const serverTimeout = Duration(seconds: 5);

  final Ref _ref;
  StreamSubscription<String>? _refresh;
  String? _token;

  /// Bumped by every [unregister]: a [register] still waiting on Firebase or the server when the person signs out
  /// must not link the phone again afterwards.
  int _generation = 0;

  PushClient get _client => _ref.read(pushClientProvider);

  /// Called when someone is signed in (sign-in, a stored session at start-up, or after changing the password, which
  /// unlinks every phone on the server).
  Future<void> register() async {
    final generation = _generation;
    try {
      await _client.requestPermission();
      final token = await _client.getToken();
      if (token != null && generation == _generation) {
        await _send(token, generation);
      }
      if (generation == _generation) {
        _refresh ??= _client.onTokenRefresh.listen((token) => unawaited(_send(token, generation)));
      }
    } on Object catch (error, stackTrace) {
      // Firebase unavailable (no Google Play services) or the server unreachable: push stays off for now.
      ErrorReporting.reportCaught(error, stackTrace, action: 'register for push');
    }
  }

  /// Called before signing out. With [server] false (the session already ended) only the phone's token is dropped.
  Future<void> unregister({bool server = true}) async {
    _generation++;
    // No more token events from here on; waiting for the cancel to finish adds nothing.
    unawaited(_refresh?.cancel());
    _refresh = null;
    final token = _token;
    _token = null;
    if (server && token != null) {
      try {
        // Short wait: signing out offline must not hang. If it times out, the token is deleted below and Firebase
        // reports it dead at the next send, which removes it on the server.
        await _ref.read(reposProvider).removePushToken(token).timeout(serverTimeout);
      } on ApiException {
        // Offline or already signed out on the server.
      } on TimeoutException {
        // As above.
      }
    }
    // Not awaited: Firebase may retry for a while without a connection.
    unawaited(
      _client.deleteToken().catchError(
        (Object error, StackTrace stackTrace) =>
            ErrorReporting.reportCaught(error, stackTrace, action: 'unregister from push'),
      ),
    );
  }

  Future<void> _send(String token, int generation) async {
    if (generation != _generation) {
      return;
    }
    try {
      await _ref.read(reposProvider).registerPushToken(token);
      if (generation == _generation) {
        _token = token;
      }
    } on ApiException {
      // Retried at the next sign-in or app start; the API client already reports unexpected failures.
    }
  }

  void _dispose() => unawaited(_refresh?.cancel());
}

/// Shows pushes that arrive while the app is open, and opens the trip, transfer or request of a tapped one.
/// Wraps the app's router (MaterialApp.router `builder`). [onOpen] navigates, given the notice's target;
/// [onReceived] lets the app reload what the notice is about (its lists have no polling, D-035).
class PushListener extends ConsumerStatefulWidget {
  const PushListener({super.key, required this.onOpen, this.onReceived, required this.child});

  final void Function(WidgetRef ref, PushNotice notice) onOpen;
  final void Function(WidgetRef ref, PushNotice notice)? onReceived;
  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  final _subscriptions = <StreamSubscription<PushNotice>>[];

  /// A tapped notice waiting for sign-in (the app was started by tapping it).
  PushNotice? _pending;

  @override
  void initState() {
    super.initState();
    final client = ref.read(pushClientProvider);
    _subscriptions
      ..add(client.onForeground.listen(_showBanner))
      ..add(client.onOpened.listen(_open));
    unawaited(client.initialNotice().then((notice) => notice == null ? null : _open(notice)));
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  void _refreshLists() {
    ref
      ..invalidate(notificationsProvider)
      ..invalidate(unreadCountProvider);
  }

  void _showBanner(PushNotice notice) {
    _refreshLists();
    if (!mounted || ref.read(sessionProvider) is! SignedIn) {
      return;
    }
    widget.onReceived?.call(ref, notice);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notice.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (notice.body.isNotEmpty) Text(notice.body, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
          ),
          action: notice.targetType == null ? null : SnackBarAction(label: 'Open', onPressed: () => _open(notice)),
        ),
      );
  }

  void _open(PushNotice notice) {
    if (!mounted) {
      return;
    }
    final session = ref.read(sessionProvider);
    if (session is! SignedIn) {
      _pending = notice;
      return;
    }
    if (notice.userId != null && notice.userId != session.me.id) {
      return; // sent to someone who used this phone before
    }
    final id = notice.notificationId;
    if (id != null) {
      unawaited(ref.read(reposProvider).markNotificationRead(id).then((_) => _refreshLists(), onError: (Object _) {}));
    }
    widget.onOpen(ref, notice);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, next) {
      final pending = _pending;
      if (next is SignedIn && pending != null) {
        _pending = null;
        // After the router has moved from the sign-in screen to home.
        WidgetsBinding.instance.addPostFrameCallback((_) => _open(pending));
      }
    });
    return widget.child;
  }
}
