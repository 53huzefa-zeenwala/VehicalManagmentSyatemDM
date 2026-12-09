import 'dart:convert';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:signature/signature.dart';

import '../state.dart';
import 'vehicle.dart';

/// G-03: the guard signs that the vehicle is leaving their lot, and the trip starts (D-072). Then the scanner opens
/// for the next vehicle.
class SignScreen extends ConsumerStatefulWidget {
  const SignScreen({super.key, required this.args});

  final VehicleArgs args;

  @override
  ConsumerState<SignScreen> createState() => _SignScreenState();
}

class _SignScreenState extends ConsumerState<SignScreen> {
  final _signature = SignatureController(penStrokeWidth: 3, exportBackgroundColor: Colors.white);
  bool _signed = false;

  @override
  void initState() {
    super.initState();
    _signature.onDrawEnd = () {
      if (!_signed) {
        setState(() => _signed = true);
      }
    };
  }

  @override
  void dispose() {
    _signature.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final png = await _signature.toPngBytes(height: 300, width: 600);
    if (png == null) {
      if (mounted) {
        setState(() => _signed = false);
      }
      return;
    }
    final scan = widget.args.scan;
    try {
      final trip = await ref
          .read(reposProvider)
          .startTrip(vehicleQrToken: scan.qr, vehicleRegistration: scan.registration, signaturePngBase64: base64Encode(png));
      ref.read(lastActionProvider.notifier).state = LastAction(
        started: true,
        registration: trip.vehicle.registrationNumber,
        atUtc: trip.startedAtUtc,
      );
      refreshAfterTripAction(ref);
      if (mounted) {
        context.go('/scan');
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showError(context, error);
      if (error.status == 409 || error.status == 404) {
        // The vehicle went out meanwhile, was blocked, or the guard's lot changed: back to the scanner.
        refreshAfterTripAction(ref);
        if (error.code == 'GUARD_HAS_NO_LOT' || error.code == 'LOT_INACTIVE') {
          await ref.read(sessionProvider.notifier).refreshMe();
        }
        if (mounted) {
          context.go('/scan');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final lot = widget.args.lookup.yourLot;
    final c = context.dm;
    return FlowScaffold(
      title: 'Start trip',
      bottom: BusyButton(label: 'Start trip', icon: Icons.play_arrow_rounded, onPressed: _signed ? _start : null),
      children: [
        Text('Your signature', style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text('Sign to confirm this vehicle is leaving ${lot.name}.', style: context.text.bodyMedium),
        const SizedBox(height: 12),
        AppCard(
          flat: true,
          child: Row(
            children: [
              Avatar(name: me.fullName, photoUrl: me.photoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me.fullName, style: context.text.titleSmall),
                    Text('${me.loginId} · ${lot.name}', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              PlateBadge(widget.args.lookup.vehicle.registrationNumber),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 250,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(DmSize.rCard),
            border: Border.all(color: c.border, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Signature(controller: _signature, backgroundColor: Colors.white),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(_signed ? 'Signed' : 'Sign inside the box', style: context.text.bodySmall),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() {
                _signature.clear();
                _signed = false;
              }),
              icon: const Icon(Icons.cleaning_services_rounded),
              label: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.schedule_rounded, size: 18, color: c.text3),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'The time out is recorded when you tap Start trip. Then the scanner opens for the next vehicle.',
                style: context.text.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
