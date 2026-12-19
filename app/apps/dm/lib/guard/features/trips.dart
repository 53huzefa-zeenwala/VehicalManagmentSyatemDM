import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';
import 'vehicle.dart';

/// G-05 Report (D-078, D-094): the vehicles this guard sent out that haven't come back yet, overdue first.
/// Vehicle in on a vehicle opens Vehicle details (G-04) without scanning it (D-092). Today's Outs and Ins are on the
/// Today screen.
class TripsScreen extends ConsumerWidget {
  const TripsScreen({super.key});

  /// Looks the vehicle up again, as a scan does: it may have come back since the list was loaded.
  Future<void> _vehicleIn(BuildContext context, WidgetRef ref, TripSummary trip) async {
    final registration = trip.vehicle.registrationNumber;
    try {
      final lookup = await ref.read(reposProvider).lookupVehicle(registration: registration);
      if (!context.mounted) {
        return;
      }
      if (lookup.openTrip == null) {
        // Never offer Start trip from here.
        showMessage(context, '$registration is already back in.');
        refreshAfterTripAction(ref);
        return;
      }
      unawaited(
        context.push('/vehicle', extra: VehicleArgs(lookup: lookup, scan: ScanResult.registration(registration))),
      );
    } on ApiException catch (error) {
      if (!context.mounted) {
        return;
      }
      showError(context, error);
      if (error.code == 'GUARD_HAS_NO_LOT' || error.code == 'LOT_INACTIVE') {
        unawaited(ref.read(sessionProvider.notifier).refreshMe());
      } else if (error.status == 404) {
        refreshAfterTripAction(ref);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(myTripsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Report')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myTripsProvider);
          await ref.read(myTripsProvider.future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
          children: [
            AsyncBody(
              value: trips,
              onRetry: () => ref.invalidate(myTripsProvider),
              data: (data) => _List(
                caption: data.open.isEmpty ? '' : "${data.open.length} out · vehicles you sent out that haven't come back yet.",
                trips: data.open,
                onVehicleIn: (trip) => _vehicleIn(context, ref, trip),
                empty: const EmptyView(
                  icon: Icons.route_rounded,
                  title: 'Nothing out',
                  message: 'Every vehicle you sent out has come back.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.caption, required this.trips, required this.onVehicleIn, required this.empty});

  final String caption;
  final List<TripSummary> trips;
  final Future<void> Function(TripSummary trip) onVehicleIn;
  final Widget empty;

  @override
  Widget build(BuildContext context) => trips.isEmpty
      ? empty
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(caption, style: context.text.bodySmall),
            const SizedBox(height: 10),
            for (final trip in trips) ...[
              TripRow(key: ValueKey(trip.id), trip: trip, onVehicleIn: () => onVehicleIn(trip)),
              const SizedBox(height: 8),
            ],
          ],
        );
}

/// One trip: open ("Out today · 08:14", Overdue) or ended ("Out 06:02 · in 08:12 at Karama Lot", time out). With
/// [onVehicleIn], a Vehicle in button under it (D-092).
class TripRow extends StatelessWidget {
  const TripRow({super.key, required this.trip, this.onVehicleIn});

  final TripSummary trip;
  final Future<void> Function()? onVehicleIn;

  String get _line {
    final out = Gst.time(trip.startedAtUtc);
    if (trip.isActive) {
      final day = Gst.dayLabel(trip.startedAtUtc);
      final when = day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : day;
      return 'Out $when · $out · from ${trip.originLot.name}';
    }
    final at = trip.endedAtUtc == null ? '' : ' ${Gst.time(trip.endedAtUtc!)}';
    if (trip.endedByAdmin) {
      return 'Out $out · ended by admin$at';
    }
    return 'Out $out · in$at at ${trip.returnLot?.name ?? 'Not at a lot'}';
  }

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    onTap: () => context.push('/trips/${trip.id}'),
    // Inside the card, so the colours are the card's own (D-090).
    child: Builder(builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconTile(trip.isActive ? Icons.local_shipping_rounded : Icons.flag_rounded, tone: Tone.neutral, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlateBadge(trip.vehicle.registrationNumber),
                  const SizedBox(height: 4),
                  Text(_line, style: context.text.bodySmall, overflow: TextOverflow.ellipsis, maxLines: 2),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (trip.isActive)
              trip.isOverdue
                  ? tripStatusBadge(trip.status, overdue: true)
                  : Icon(Icons.chevron_right_rounded, color: context.dm.text3)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (trip.totalSeconds != null)
                    Text(formatDuration(Duration(seconds: trip.totalSeconds!)), style: context.text.titleSmall),
                  const SizedBox(height: 4),
                  trip.endedByAdmin
                      ? const StatusBadge('Admin', tone: Tone.info, icon: Icons.admin_panel_settings_rounded)
                      : tripStatusBadge(trip.status),
                ],
              ),
          ],
        ),
        if (onVehicleIn != null) ...[
          const SizedBox(height: 10),
          BusyButton(label: 'Vehicle in', icon: Icons.login_rounded, onPressed: onVehicleIn),
        ],
      ],
    )),
  );
}

/// A trip's facts: out from where and by whom, in to where, times (no signature, D-086).
class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripDetailProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text('Trip #$id')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(tripDetailProvider(id));
          await ref.read(tripDetailProvider(id).future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
          children: [
            AsyncBody(
              value: trip,
              onRetry: () => ref.invalidate(tripDetailProvider(id)),
              data: (detail) => TripFactsCard(trip: detail),
            ),
          ],
        ),
      ),
    );
  }
}
