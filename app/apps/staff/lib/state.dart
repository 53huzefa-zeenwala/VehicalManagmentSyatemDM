import 'package:dm_core/dm_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// G-05: trips this guard started, those still open and those ended today. Refreshed after every Start / End, on
/// pull-to-refresh and when a push arrives (no polling, D-035).
final myTripsProvider = FutureProvider.autoDispose<GuardTrips>((ref) => ref.watch(reposProvider).myTrips());

final lotsProvider = FutureProvider.autoDispose<List<Lot>>((ref) => ref.watch(reposProvider).lots());

final tripDetailProvider = FutureProvider.autoDispose.family<TripDetail, int>(
  (ref, id) => ref.watch(reposProvider).trip(id),
);

/// What the guard last did, shown on the scanner (G-01) so they know the Start or End went through.
class LastAction {
  const LastAction({required this.started, required this.registration, required this.atUtc, this.warnings = const []});

  /// True for a Start (Out), false for an End (In).
  final bool started;
  final String registration;
  final DateTime atUtc;

  /// Non-blocking warnings from the API, e.g. the lot is now over capacity.
  final List<Notice> warnings;

  String get text => '${started ? 'Trip started' : 'Trip ended'} · $registration · ${Gst.time(atUtc)}';
}

/// Cleared on every sign-in, so the next guard doesn't see the last one's action.
final lastActionProvider = StateProvider<LastAction?>((ref) {
  ref.watch(sessionProvider.select((s) => s is SignedIn ? s.me.id : null));
  return null;
});

/// After a Start or End: everything that shows trips, lots or counts is out of date.
void refreshAfterTripAction(WidgetRef ref) {
  ref
    ..invalidate(myTripsProvider)
    ..invalidate(lotsProvider)
    ..invalidate(myProfileProvider);
}
