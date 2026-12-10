import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';

enum _View { open, today }

/// G-05 My trips (D-078): Total Out, the vehicles this guard sent out that haven't come back yet (overdue first), and
/// Today's Out, the vehicles they sent out today, still out or back.
class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  _View _view = _View.open;

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(myTripsProvider);
    final counts = trips.valueOrNull;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myTripsProvider);
        await ref.read(myTripsProvider.future).then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, 12, DmSize.gutter, 24),
        children: [
          Text('My trips', style: context.text.headlineMedium),
          const SizedBox(height: 12),
          SegmentedButton<_View>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: _View.open,
                label: Text(counts == null ? 'Total Out' : 'Total Out · ${counts.open.length}'),
              ),
              ButtonSegment(
                value: _View.today,
                label: Text(counts == null ? "Today's Out" : "Today's Out · ${counts.outToday.length}"),
              ),
            ],
            selected: {_view},
            onSelectionChanged: (value) => setState(() => _view = value.first),
          ),
          const SizedBox(height: 14),
          AsyncBody(
            value: trips,
            onRetry: () => ref.invalidate(myTripsProvider),
            data: (data) => switch (_view) {
              _View.open => _List(
                caption: "Vehicles you sent out that haven't come back yet.",
                trips: data.open,
                empty: const EmptyView(
                  icon: Icons.route_rounded,
                  title: 'Nothing out',
                  message: 'Every vehicle you sent out has come back.',
                ),
              ),
              _View.today => _List(
                caption: 'Vehicles you sent out today, still out or back.',
                trips: data.outToday,
                empty: const EmptyView(
                  icon: Icons.route_rounded,
                  title: 'Nothing sent out today',
                  message: 'Vehicles you scan Out today show here.',
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.caption, required this.trips, required this.empty});

  final String caption;
  final List<TripSummary> trips;
  final Widget empty;

  @override
  Widget build(BuildContext context) => trips.isEmpty
      ? empty
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(caption, style: context.text.bodySmall),
            const SizedBox(height: 10),
            for (final trip in trips) ...[TripRow(trip: trip), const SizedBox(height: 8)],
          ],
        );
}

/// One trip: open ("Out today · 08:14", Overdue) or ended ("Out 06:02 · in 08:12 at Karama Lot", time out).
class TripRow extends StatelessWidget {
  const TripRow({super.key, required this.trip});

  final TripSummary trip;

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
    child: Row(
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
  );
}

/// A trip's facts: out from where and by whom, in to where, times, signature.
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
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 24),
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
