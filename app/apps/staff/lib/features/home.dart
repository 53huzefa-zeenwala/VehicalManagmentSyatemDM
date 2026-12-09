import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';

/// G-00 Home (D-076): the first screen. The Scan button, the guard's lot and its free spaces, and their last Outs
/// and Ins. After a Start or End the guard lands here, with the action confirmed at the top.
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
          Text('Recent', style: context.text.titleMedium),
          const SizedBox(height: 10),
          AsyncBody(
            value: ref.watch(myTripsProvider),
            onRetry: () => ref.invalidate(myTripsProvider),
            data: (data) => data.recent.isEmpty
                ? const EmptyView(
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'Nothing yet',
                    message: 'Vehicles you send out or bring in show here.',
                  )
                : Column(
                    children: [
                      for (final action in data.recent) ...[_RecentRow(action: action), const SizedBox(height: 8)],
                    ],
                  ),
          ),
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

/// One Out or In: plate, what and when; opens the trip.
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.action});

  final GuardActionEntry action;

  @override
  Widget build(BuildContext context) {
    final day = Gst.dayLabel(action.atUtc);
    final trip = action.trip;
    final where = action.isOut ? 'from ${trip.originLot.name}' : 'at ${trip.returnLot?.name ?? 'your lot'}';
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push('/trips/${trip.id}'),
      child: Row(
        children: [
          IconTile(action.isOut ? Icons.logout_rounded : Icons.login_rounded, tone: Tone.neutral, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlateBadge(trip.vehicle.registrationNumber),
                const SizedBox(height: 4),
                Text(
                  '$day · ${Gst.time(action.atUtc)} · $where',
                  style: context.text.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action.isOut
              ? const StatusBadge('Out', tone: Tone.ok, icon: Icons.logout_rounded)
              : const StatusBadge('In', tone: Tone.live, icon: Icons.login_rounded),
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
