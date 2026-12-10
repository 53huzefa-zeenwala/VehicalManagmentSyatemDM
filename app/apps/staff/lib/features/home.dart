import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';

/// G-00 Home (D-076): the first screen. The Scan button, the guard's lot and its free spaces, and today's Outs and Ins
/// (D-078). After a Start or End the guard lands here, with the action confirmed at the top.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    refreshAfterTripAction(ref);
    await Future.wait([
      ref.read(myTripsProvider.future).then((_) {}, onError: (_) {}),
      ref.read(lotsProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final last = ref.watch(lastActionProvider);
    final lot = me.lot;
    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, 12, DmSize.gutter, 24),
        children: [
          Text('Hello, ${me.fullName.split(' ').first}', style: context.text.headlineMedium),
          Text(lot == null ? 'Guard · no lot yet' : 'Guard · ${lot.name}', style: context.text.bodySmall),
          if (last != null) ...[const SizedBox(height: 14), _LastActionBanner(action: last)],
          const SizedBox(height: 14),
          if (lot == null)
            const AppCard(child: NoLotView())
          else ...[
            const _ScanCard(),
            const SizedBox(height: 12),
            _SpaceCard(lotId: lot.id),
          ],
          const SizedBox(height: 22),
          const _TodaySection(),
        ],
      ),
    );
  }
}

/// The main action: opens the Scan tab.
class _ScanCard extends StatelessWidget {
  const _ScanCard();

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    return Semantics(
      button: true,
      label: 'Scan vehicle',
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(DmSize.rHero),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: c.hero),
          child: InkWell(
            onTap: () => context.go('/scan'),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 34),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Scan vehicle', style: dmStyle(20, FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text(
                          'Out starts a trip, In ends it.',
                          style: dmStyle(13, FontWeight.w500, color: Colors.white.withValues(alpha: .8)),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The guard's lot: free spaces of the total, with a fill bar.
class _SpaceCard extends ConsumerWidget {
  const _SpaceCard({required this.lotId});

  final int lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.dm;
    return AsyncBody(
      value: ref.watch(lotsProvider),
      onRetry: () => ref.invalidate(lotsProvider),
      data: (lots) {
        final lot = lots.where((l) => l.id == lotId).firstOrNull;
        if (lot == null) {
          return const SizedBox.shrink();
        }
        final total = lot.total;
        final freeColor = total.isFull ? c.danger : (total.fill >= .85 ? c.warn : c.primary);
        return AppCard(
          onTap: () => context.push('/lot'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconTile(Icons.local_parking_rounded, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your lot', style: context.text.labelSmall),
                        Text(lot.name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${total.available}', style: dmStyle(26, FontWeight.w800, color: freeColor, tabular: true)),
                      Text('free of ${total.capacity}', style: context.text.labelSmall),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CapacityBar(fill: total.fill, isFull: total.isFull),
            ],
          ),
        );
      },
    );
  }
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
        Text('Today', style: context.text.titleMedium),
        const SizedBox(height: 10),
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
      child: Row(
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
      ),
    );
  }
}

/// Confirms the last Start or End (and any lot warning from it).
class _LastActionBanner extends StatelessWidget {
  const _LastActionBanner({required this.action});

  final LastAction action;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final warning = action.warnings.firstOrNull;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: warning == null ? c.pSoft : c.wSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              warning == null ? Icons.check_circle_rounded : Icons.warning_rounded,
              size: 20,
              color: warning == null ? c.onPSoft : c.warn,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(action.text, style: dmStyle(14, FontWeight.w700, color: c.text)),
                  if (warning != null) Text(warning.message, style: dmStyle(12.5, FontWeight.w500, color: c.text2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
