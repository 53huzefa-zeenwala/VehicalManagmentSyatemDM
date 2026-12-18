import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';

/// Today (D-078, D-090; opened from the Home tile): the vehicles this guard sent Out today (still out or back) or
/// brought In today, picked with Out · n | In · n.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Today')),
    body: RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myTripsProvider);
        await ref.read(myTripsProvider.future).then((_) {}, onError: (_) {});
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
        children: const [_TodaySection()],
      ),
    ),
  );
}

/// Today's Outs (vehicles this guard sent out today, still out or back) or Ins (vehicles they brought in today), picked
/// with the Out · n | In · n buttons; opens on Out (D-078).
class _TodaySection extends ConsumerStatefulWidget {
  const _TodaySection();

  @override
  ConsumerState<_TodaySection> createState() => _TodaySectionState();
}

class _TodaySectionState extends ConsumerState<_TodaySection> {
  bool _showOut = true;

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(myTripsProvider);
    final counts = trips.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: true,
              icon: const Icon(Icons.logout_rounded),
              label: Text(counts == null ? 'Out' : 'Out · ${counts.outToday.length}'),
            ),
            ButtonSegment(
              value: false,
              icon: const Icon(Icons.login_rounded),
              label: Text(counts == null ? 'In' : 'In · ${counts.inToday.length}'),
            ),
          ],
          selected: {_showOut},
          onSelectionChanged: (value) => setState(() => _showOut = value.first),
        ),
        const SizedBox(height: 12),
        AsyncBody(
          value: trips,
          onRetry: () => ref.invalidate(myTripsProvider),
          data: (data) {
            final list = _showOut ? data.outToday : data.inToday;
            if (list.isEmpty) {
              return EmptyView(
                icon: _showOut ? Icons.logout_rounded : Icons.login_rounded,
                title: _showOut ? 'Nothing sent out today' : 'Nothing brought in today',
                message: _showOut ? 'Vehicles you scan Out show here.' : 'Vehicles you scan In show here.',
              );
            }
            return Column(
              children: [
                for (final trip in list) ...[_TodayRow(trip: trip, isOut: _showOut), const SizedBox(height: 8)],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One Out ("15:16 · from Parking 2", and when it came back) or In ("15:20 · at Parking 2"); opens the trip.
class _TodayRow extends StatelessWidget {
  const _TodayRow({required this.trip, required this.isOut});

  final TripSummary trip;
  final bool isOut;

  @override
  Widget build(BuildContext context) {
    final ended = trip.endedAtUtc;
    final String line;
    if (isOut) {
      final back = switch (ended) {
        null => '',
        _ when trip.endedByAdmin => ' · ended by admin ${Gst.time(ended)}',
        _ => ' · back ${Gst.time(ended)}',
      };
      line = '${Gst.time(trip.startedAtUtc)} · from ${trip.originLot.name}$back';
    } else {
      line = '${Gst.time(ended ?? trip.startedAtUtc)} · at ${trip.returnLot?.name ?? 'your lot'}';
    }
    final Widget badge = !isOut
        ? const StatusBadge('In', tone: Tone.live, icon: Icons.login_rounded)
        : trip.isActive
        ? const StatusBadge('Out', tone: Tone.ok, icon: Icons.logout_rounded)
        : const StatusBadge('Back', tone: Tone.neutral, icon: Icons.task_alt_rounded);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push('/trips/${trip.id}'),
      child: Builder(builder: (context) => Row(
        children: [
          IconTile(isOut ? Icons.logout_rounded : Icons.login_rounded, tone: Tone.neutral, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlateBadge(trip.vehicle.registrationNumber),
                const SizedBox(height: 4),
                Text(line, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          badge,
        ],
      )),
    );
  }
}
