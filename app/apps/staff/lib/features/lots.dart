import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';

/// G-06 My lot: the guard's own lot only (D-076): free spaces in total and per vehicle type (LOT-07); tap it for the
/// detail (D-077). No map in v1 (D-056).
class LotsScreen extends ConsumerWidget {
  const LotsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yourLotId = ref.watch(meProvider.select((me) => me.lot?.id));
    if (yourLotId == null) {
      return const Center(child: NoLotView());
    }
    final lots = ref.watch(lotsProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(lotsProvider);
        await ref.read(lotsProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, 12, DmSize.gutter, 24),
        children: [
          Text('Your lot', style: context.text.headlineMedium),
          const SizedBox(height: 12),
          AsyncBody(
            value: lots,
            onRetry: () => ref.invalidate(lotsProvider),
            data: (items) {
              final lot = items.where((l) => l.id == yourLotId).firstOrNull;
              return lot == null
                  ? const EmptyView(
                      icon: Icons.local_parking_rounded,
                      title: 'Your lot is not available',
                      message: 'It may have been closed. Ask an admin.',
                    )
                  : _LotCard(lot: lot, onTap: () => context.push('/lot'));
            },
          ),
        ],
      ),
    );
  }
}

/// G-06a lot detail (D-077): the guard's lot, then a fill bar per vehicle type with the vehicles parked there now.
class LotDetailScreen extends ConsumerWidget {
  const LotDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lotId = ref.watch(meProvider.select((me) => me.lot?.id));
    return Scaffold(
      appBar: AppBar(title: const Text('Your lot')),
      body: lotId == null
          ? const Center(child: NoLotView())
          : RefreshIndicator(
              onRefresh: () async {
                ref
                  ..invalidate(lotsProvider)
                  ..invalidate(lotVehiclesProvider(lotId));
                await ref.read(lotVehiclesProvider(lotId).future).then((_) {}, onError: (_) {});
              },
              child: AsyncBody(
                value: ref.watch(lotsProvider),
                onRetry: () => ref.invalidate(lotsProvider),
                data: (lots) {
                  final lot = lots.where((l) => l.id == lotId).firstOrNull;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 24),
                    children: lot == null
                        ? const [
                            EmptyView(
                              icon: Icons.local_parking_rounded,
                              title: 'Your lot is not available',
                              message: 'It may have been closed. Ask an admin.',
                            ),
                          ]
                        : [
                            _LotCard(lot: lot),
                            const SectionLabel('By vehicle type'),
                            AsyncBody(
                              value: ref.watch(lotVehiclesProvider(lotId)),
                              onRetry: () => ref.invalidate(lotVehiclesProvider(lotId)),
                              data: (vehicles) => LotTypeBreakdown(lot: lot, vehicles: vehicles),
                            ),
                          ],
                  );
                },
              ),
            ),
    );
  }
}

class _LotCard extends StatelessWidget {
  const _LotCard({required this.lot, this.onTap});

  final Lot lot;

  /// Opens the detail; null on the detail itself, which lists the types below the card instead of these badges.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final total = lot.total;
    final freeColor = total.isFull ? c.danger : (total.fill >= .85 ? c.warn : c.primary);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lot.name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis),
                    Text('${lot.hours} · ${apiName(lot.lotType)}', style: context.text.bodySmall),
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
          const SizedBox(height: 10),
          CapacityBar(fill: total.fill, isFull: total.isFull),
          if (onTap != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final type in lot.byType.where((t) => t.capacity != null))
                  StatusBadge(
                    '${type.type} ${type.available}/${type.capacity}',
                    tone: (type.available ?? 1) <= 0 ? Tone.warn : Tone.neutral,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(lot.address, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
