import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'common.dart';
import 'scan.dart';

/// S-14: change the vehicle; the same trip continues in a new segment (TRP-07, D-012). Handing the trip to another
/// driver is now an emergency request to the admins (D-064).
class SwapScreen extends ConsumerStatefulWidget {
  const SwapScreen({super.key});

  @override
  ConsumerState<SwapScreen> createState() => _SwapScreenState();
}

class _SwapScreenState extends ConsumerState<SwapScreen> {
  final _reason = TextEditingController();
  ScanResult? _newVehicle;
  VehicleCard? _newVehicleCard;
  int? _oldVehicleLot = LotPlacePicker.notChosen;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _scanNewVehicle() async {
    final result = await scanVehicle(context, purpose: 'Scan the new vehicle');
    if (result == null || !mounted) {
      return;
    }
    try {
      final lookup = await ref.read(reposProvider).lookupVehicle(qr: result.qr, registration: result.registration);
      setState(() {
        _newVehicle = result;
        _newVehicleCard = lookup.vehicle;
      });
    } on ApiException catch (error) {
      if (mounted) {
        showError(context, error);
      }
    }
  }

  Future<void> _submit(TripDetail trip) async {
    try {
      final updated = await ref.read(reposProvider).swapVehicle(
        trip.id,
        newVehicleQrToken: _newVehicle!.qr,
        newVehicleRegistration: _newVehicle!.registration,
        reason: _reason.text.trim(),
        oldVehicleLotId: _oldVehicleLot,
      );
      ref.read(activeTripProvider.notifier).set(updated);
      refreshAfterTripAction(ref);
      if (mounted) {
        showMessage(context, 'Vehicle changed. The trip continues.');
        context.pop();
      }
    } on ApiException catch (error) {
      if (mounted && !await leaveIfTripGone(context, ref, error) && mounted) {
        showError(context, error);
      }
    }
  }

  bool get _ready => _reason.text.trim().isNotEmpty && _newVehicle != null && _oldVehicleLot != LotPlacePicker.notChosen;

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(activeTripProvider).valueOrNull;
    if (trip == null) {
      return const FlowScaffold(
        title: 'Swap vehicle',
        children: [EmptyView(icon: Icons.directions_car_rounded, title: 'No trip running', message: 'There is nothing to swap.')],
      );
    }
    return FlowScaffold(
      title: 'Swap vehicle',
      bottom: BusyButton(
        label: 'Confirm swap',
        icon: Icons.sync_alt_rounded,
        onPressed: _ready ? () => _submit(trip) : null,
      ),
      children: [
        Text('Change the vehicle', style: context.text.titleLarge),
        ..._vehicleFields(trip),
        const SectionLabel('Reason'),
        TextField(
          controller: _reason,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Why is it changing?'),
        ),
      ],
    );
  }

  List<Widget> _vehicleFields(TripDetail trip) => [
    const SectionLabel('New vehicle'),
    if (_newVehicleCard == null)
      OutlinedButton.icon(
        onPressed: _scanNewVehicle,
        icon: const Icon(Icons.qr_code_scanner_rounded),
        label: const Text('Scan the new vehicle'),
      )
    else ...[
      VehicleCardView(vehicle: _newVehicleCard!),
      TextButton(onPressed: _scanNewVehicle, child: const Text('Scan a different vehicle')),
    ],
    SectionLabel('Where is ${trip.currentVehicle.registrationNumber} left?'),
    LotPlacePicker(
      selected: _oldVehicleLot,
      preferredLotId: trip.originLot.id,
      onChanged: (value) => setState(() => _oldVehicleLot = value),
    ),
    const SizedBox(height: 12),
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.dm.iSoft, borderRadius: BorderRadius.circular(16)),
      child: Text('Same trip, new segment: your time keeps counting.', style: dmStyle(13.5, FontWeight.w600, color: context.dm.info)),
    ),
  ];
}
