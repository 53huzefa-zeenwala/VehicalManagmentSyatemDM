import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';

/// S-22: a transfer an admin gave to me (D-062). I confirm departure when I take the vehicle (not while on a trip,
/// D-026) and arrival when it's parked.
class TransferScreen extends ConsumerWidget {
  const TransferScreen({super.key, required this.id});

  final int id;

  Future<void> _act(BuildContext context, WidgetRef ref, Transfer transfer) async {
    final repos = ref.read(reposProvider);
    final departing = transfer.status == TransferStatus.pendingDeparture;
    try {
      final updated = departing ? await repos.departTransfer(id) : await repos.arriveTransfer(id);
      ref
        ..invalidate(transferProvider(id))
        ..invalidate(transferTasksProvider)
        ..invalidate(lotsProvider)
        ..invalidate(myProfileProvider); // driving now, transfers driven
      if (context.mounted) {
        showMessage(
          context,
          departing
              ? 'Departure confirmed. You are driving this transfer.'
              : 'Arrival confirmed at ${updated.toLot.name}.',
        );
      }
    } on ApiException catch (error) {
      // Reassigned (404) or cancelled (409) meanwhile: show the current state, not stale buttons.
      ref
        ..invalidate(transferProvider(id))
        ..invalidate(transferTasksProvider)
        ..invalidate(myProfileProvider);
      if (context.mounted) {
        showError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfer = ref.watch(transferProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('Transfer')),
      body: AsyncBody(
        value: transfer,
        onRetry: () => ref.invalidate(transferProvider(id)),
        data: (t) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 24),
            children: [
              WarningsBanner(warnings: t.warnings),
              TransferFactsCard(transfer: t),
              const SizedBox(height: 16),
              if (t.status == TransferStatus.pendingDeparture) ...[
                Text(
                  'An admin chose you to drive this. Confirm departure when you take the vehicle. You can’t be on a trip at the same time.',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 10),
                BusyButton(
                  label: 'Confirm departure',
                  icon: Icons.local_shipping_rounded,
                  onPressed: () => _act(context, ref, t),
                ),
              ],
              if (t.status == TransferStatus.inTransit) ...[
                Text('Confirm arrival once the vehicle is parked at ${t.toLot.name}.', style: context.text.bodySmall),
                const SizedBox(height: 10),
                BusyButton(label: 'Confirm arrival', icon: Icons.flag_rounded, onPressed: () => _act(context, ref, t)),
              ],
            ],
          );
        },
      ),
    );
  }
}
