import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'common.dart';

/// S-15: the driver asks the admins to cancel the ride or give the trip to another driver, with a reason (D-064).
/// The trip keeps running until an admin answers; drivers can't cancel or hand over a trip themselves.
class EmergencyRequestScreen extends ConsumerStatefulWidget {
  const EmergencyRequestScreen({super.key});

  @override
  ConsumerState<EmergencyRequestScreen> createState() => _EmergencyRequestScreenState();
}

class _EmergencyRequestScreenState extends ConsumerState<EmergencyRequestScreen> {
  TripRequestKind? _kind;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _ready => _kind != null && _reason.text.trim().length >= 3;

  Future<void> _submit(TripDetail trip) async {
    final activeTrip = ref.read(activeTripProvider.notifier); // kept: the driver may leave while it sends
    try {
      final updated = await ref.read(reposProvider).sendTripRequest(trip.id, kind: _kind!, reason: _reason.text.trim());
      activeTrip.set(updated);
      if (mounted) {
        showMessage(context, 'Request sent. The admins have been notified.');
        context.pop();
      }
    } on ApiException catch (error) {
      if (!mounted || await leaveIfTripGone(context, ref, error) || !mounted) {
        return;
      }
      showError(context, error);
      if (error.code == 'REQUEST_ALREADY_OPEN') {
        await activeTrip.refresh(); // shows the request already waiting
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(activeTripProvider).valueOrNull;
    if (trip == null) {
      return const FlowScaffold(
        title: 'Emergency request',
        children: [EmptyView(icon: Icons.directions_car_rounded, title: 'No trip running', message: 'Requests are for a running trip.')],
      );
    }
    final open = trip.openRequest;
    if (open != null) {
      return FlowScaffold(
        title: 'Emergency request',
        children: [
          Text('Request sent', style: context.text.titleLarge),
          const SizedBox(height: 6),
          Text(
            "An admin will answer it; you'll get a notification. Until then, the trip keeps running.",
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 14),
          TripRequestCard(request: open),
        ],
      );
    }
    return FlowScaffold(
      title: 'Emergency request',
      bottom: BusyButton(
        label: 'Send request',
        icon: Icons.sos_rounded,
        danger: true,
        onPressed: _ready ? () => _submit(trip) : null,
      ),
      children: [
        Text('What do you need?', style: context.text.titleLarge),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OptionCard(
                icon: Icons.cancel_rounded,
                title: 'Cancel ride',
                subtitle: 'An admin stops the trip',
                tone: Tone.bad,
                selected: _kind == TripRequestKind.cancelRide,
                onTap: () => setState(() => _kind = TripRequestKind.cancelRide),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OptionCard(
                icon: Icons.swap_horiz_rounded,
                title: 'Change driver',
                subtitle: 'An admin picks who takes over',
                tone: Tone.warn,
                selected: _kind == TripRequestKind.changeDriver,
                onTap: () => setState(() => _kind = TripRequestKind.changeDriver),
              ),
            ),
          ],
        ),
        const SectionLabel('Reason (required)'),
        TextField(
          controller: _reason,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'What happened?'),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: context.dm.iSoft, borderRadius: BorderRadius.circular(16)),
          child: Text(
            "Every admin is notified. The trip keeps running until one answers; you'll get a notification.",
            style: dmStyle(13.5, FontWeight.w600, color: context.dm.info),
          ),
        ),
      ],
    );
  }
}
