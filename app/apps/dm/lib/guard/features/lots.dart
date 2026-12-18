import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import 'scan.dart';

/// G-06 Your lot (D-076, D-077, D-090; opened from the Home tile): the guard's own lot, then parked / capacity per
/// vehicle type with the vehicles parked there now (D-085).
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
                    padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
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
  const _LotCard({required this.lot});

  final Lot lot;

  @override
  Widget build(BuildContext context) {
    final total = lot.total;
    return AppCard(
      // Inside the card, so the colours are the card's own (D-090).
      child: Builder(
        builder: (context) {
          final c = context.dm;
          final freeColor = total.isFull ? c.danger : (total.fill >= .85 ? c.warn : c.primary);
          return Column(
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
              const SizedBox(height: 6),
              Text(lot.address, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          );
        },
      ),
    );
  }
}
