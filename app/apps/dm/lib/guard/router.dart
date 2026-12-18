import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/home.dart';
import 'features/lots.dart';
import 'features/profile.dart';
import 'features/scan.dart';
import 'features/trips.dart';
import 'features/vehicle.dart';
import 'shell.dart';
import 'state.dart';

/// Guard (staff) navigation (D-072, D-076, D-088): tabs Home · Trips · Scan · Lots · Profile; Vehicle details pushed on
/// top. Also shows sign-in for everyone while signed out (see DmApp).
final routerProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<SessionState>(ref.read(sessionProvider));
  ref
    ..listen(sessionProvider, (_, next) => session.value = next)
    ..onDispose(session.dispose);

  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: session,
    redirect: (context, state) {
      final location = state.matchedLocation;
      return switch (session.value) {
        SessionChecking() => location == '/splash' ? null : '/splash',
        SignedOut() => location == '/login' ? null : '/login',
        UpdateRequired() => location == '/update' ? null : '/update',
        // An admin is shown the admin router (DmApp); this one waits on the splash meanwhile.
        SignedIn(:final me) when me.role != UserRole.guard => location == '/splash' ? null : '/splash',
        SignedIn() => (location == '/login' || location == '/splash' || location == '/update') ? '/home' : null,
      };
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/update', builder: (_, _) => const UpdateRequiredScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => GuardShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/trips', builder: (_, _) => const TripsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/scan', builder: (_, _) => const ScanScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/lots', builder: (_, _) => const LotsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      GoRoute(
        path: '/vehicle',
        // The scanned vehicle is passed in memory; if it is gone (router refresh), go back to the scanner.
        redirect: (_, state) => state.extra is VehicleArgs ? null : '/scan',
        builder: (_, state) => VehicleScreen(args: state.extra! as VehicleArgs),
      ),
      GoRoute(
        path: '/trips/:id',
        builder: (_, state) => TripDetailScreen(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/lot', builder: (_, _) => const LotDetailScreen()),
      GoRoute(path: '/profile/password', builder: (_, _) => const ChangePasswordScreen()),
    ],
  );
  // Screen trail for crash reports (D-060): every location change, including tab switches.
  void track() => ErrorReporting.screen(router.routerDelegate.currentConfiguration.uri.path);
  router.routerDelegate.addListener(track);
  ref.onDispose(() => router.routerDelegate.removeListener(track));
  return router;
});

/// A tapped push notification (D-061): a trip notice (an admin ended a trip you started) opens that trip.
void openPush(WidgetRef ref, PushNotice notice) {
  if (notice.targetType == 'Trip' && notice.targetId != null) {
    unawaited(ref.read(routerProvider).push('/trips/${notice.targetId}'));
  }
}

/// A push arrived while the app is open: reload what it is about (no polling, D-035).
void onPushReceived(WidgetRef ref, PushNotice notice) {
  refreshAfterTripAction(ref);
  if (notice.targetType == 'Trip' && notice.targetId != null) {
    ref.invalidate(tripDetailProvider(notice.targetId!));
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(gradient: context.dm.hero),
      child: const Center(child: CircularProgressIndicator(color: Colors.white)),
    ),
  );
}
