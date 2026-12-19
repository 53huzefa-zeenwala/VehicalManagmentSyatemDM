import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';

/// The scanned vehicle, passed in memory from the scanner to Vehicle details.
class VehicleArgs {
  const VehicleArgs({required this.lookup, required this.scan});

  final VehicleLookup lookup;
  final ScanResult scan;
}

/// Vehicle details after a scan. Out (G-02): Start trip starts it at once, no signature (D-086), or why it can't go
/// out (G-02c); a vehicle recorded at another lot moves to the guard's lot first (G-02b). In (G-04): its open trip and
/// End trip. After either, Home confirms it (D-076).
class VehicleScreen extends ConsumerWidget {
  const VehicleScreen({super.key, required this.args});

  final VehicleArgs args;

  VehicleLookup get _lookup => args.lookup;

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final scan = args.scan;
    try {
      final trip = await ref.read(reposProvider).startTrip(vehicleQrToken: scan.qr, vehicleRegistration: scan.registration);
      ref.read(lastActionProvider.notifier).state = LastAction(
        started: true,
        registration: trip.vehicle.registrationNumber,
        atUtc: trip.startedAtUtc,
      );
      refreshAfterTripAction(ref);
      if (context.mounted) {
        context.go('/home');
      }
    } on ApiException catch (error) {
      if (!context.mounted) {
        return;
      }
      showError(context, error);
      if (error.status == 409 || error.status == 404) {
        // The vehicle went out meanwhile, was blocked, or the guard's lot changed: back to the scanner.
        refreshAfterTripAction(ref);
        if (error.code == 'GUARD_HAS_NO_LOT' || error.code == 'LOT_INACTIVE') {
          await ref.read(sessionProvider.notifier).refreshMe();
        }
        if (context.mounted) {
          context.go(scanPath(ScanDirection.goingOut));
        }
      }
    }
  }

  Future<void> _end(BuildContext context, WidgetRef ref, TripSummary trip) async {
    try {
      final ended = await ref.read(reposProvider).endTrip(trip.id);
      ref.read(lastActionProvider.notifier).state = LastAction(
        started: false,
        registration: ended.vehicle.registrationNumber,
        atUtc: ended.endedAtUtc ?? DateTime.now().toUtc(),
        warnings: ended.warnings,
      );
      refreshAfterTripAction(ref);
      if (context.mounted) {
        context.go('/home');
      }
    } on ApiException catch (error) {
      if (!context.mounted) {
        return;
      }
      showError(context, error);
      if (error.status == 409 || error.status == 404) {
        // Ended meanwhile (another guard, an admin) or the guard's lot changed: back to the scanner.
        refreshAfterTripAction(ref);
        context.go(scanPath(ScanDirection.comingIn));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookup = _lookup;
    final trip = lookup.openTrip;
    final comingIn = lookup.isComingIn && trip != null;
    final block = lookup.blockReason;
    return FlowScaffold(
      title: 'Vehicle',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(
            child: comingIn
                ? const StatusBadge('In', tone: Tone.live, icon: Icons.login_rounded)
                : const StatusBadge('Out', tone: Tone.ok, icon: Icons.logout_rounded),
          ),
        ),
      ],
      bottom: block != null
          ? OutlinedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan another vehicle'),
            )
          : comingIn
          ? BusyButton(label: 'End trip', icon: Icons.flag_rounded, onPressed: () => _end(context, ref, trip))
          : BusyButton(label: 'Start trip', icon: Icons.play_arrow_rounded, onPressed: () => _start(context, ref)),
      children: [
        VehicleCardView(
          vehicle: lookup.vehicle,
          badge: comingIn ? const StatusBadge('On trip', tone: Tone.live, icon: Icons.radio_button_checked_rounded) : null,
        ),
        if (block != null) ...[
          const SizedBox(height: 12),
          _Note(text: block.message, icon: Icons.block_rounded, background: context.dm.dSoft, foreground: context.dm.dText),
        ] else if (comingIn) ...[
          const SizedBox(height: 12),
          _OpenTripCard(trip: trip, yourLot: lookup.yourLot),
          if (lookup.space case final space?) ...[const SizedBox(height: 12), _SpaceNote(lot: lookup.yourLot, space: space)],
        ] else ...[
          if (lookup.movesToYourLot) ...[
            const SizedBox(height: 12),
            _Note(
              text: lookup.vehicle.currentLot == null
                  ? 'Recorded as not at a lot. Starting moves it to ${lookup.yourLot.name} first, and that move is logged.'
                  : 'Recorded at ${lookup.vehicle.currentLot!.name}, not yours. Starting moves it to '
                        '${lookup.yourLot.name} first, and that move is logged.',
              icon: Icons.info_rounded,
              background: context.dm.aSoft,
              foreground: context.dm.aText,
            ),
          ],
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan a different vehicle'),
          ),
        ],
      ],
    );
  }
}

/// Vehicle card: photo or illustration, plate, status, details.
class VehicleCardView extends StatelessWidget {
  const VehicleCardView({super.key, required this.vehicle, this.badge});

  final VehicleCard vehicle;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: vehicle.photoUrl != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AuthImage(vehicle.photoUrl!, height: 130, width: double.infinity),
                )
              : Illustration(vehicle.category.toLowerCase().contains('car') ? 'car' : 'truck', height: 100),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          // A long plate on a small phone pushes the badge to the next line.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [PlateBadge(vehicle.registrationNumber, large: true), badge ?? vehicleStatusBadge(vehicle.status)],
          ),
        ),
        const SizedBox(height: 10),
        KeyValueRow('Category · type', '${vehicle.category} · ${vehicle.type}'),
        KeyValueRow('Brand · model', '${vehicle.brand} ${vehicle.model}'),
        KeyValueRow('Colour', vehicle.colour),
        if (badge == null) KeyValueRow('Parked at', vehicle.currentLot?.name ?? 'Not at a lot'),
      ],
    ),
  );
}

class _OpenTripCard extends StatelessWidget {
  const _OpenTripCard({required this.trip, required this.yourLot});

  final TripSummary trip;
  final LotRef yourLot;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Builder(builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Open trip', style: context.text.titleSmall),
            const Spacer(),
            Ticker(
              builder: (_, now) => Text(
                '${formatDuration(now.difference(trip.startedAtUtc))} out',
                style: dmStyle(14, FontWeight.w700, color: trip.isOverdue ? context.dm.dText : context.dm.text, tabular: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        KeyValueRow('Out from', trip.originLot.name),
        KeyValueRow('Out at', '${Gst.dayLabel(trip.startedAtUtc)} · ${Gst.time(trip.startedAtUtc)}'),
        KeyValueRow('Started by', trip.startedBy.fullName),
        KeyValueRow('Comes in to', '${yourLot.name} (your lot)'),
      ],
    )),
  );
}

/// Free spaces for this vehicle's type at the guard's lot. Full is only a warning: the vehicle still comes in (BR-09).
class _SpaceNote extends StatelessWidget {
  const _SpaceNote({required this.lot, required this.space});

  final LotRef lot;
  final LotTypeOccupancy space;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final free = space.available ?? 0;
    final type = space.type.toLowerCase();
    return _Note(
      text: free > 0
          ? '${lot.name}: $free $type ${free == 1 ? 'space' : 'spaces'} free'
          : '${lot.name}: no free $type spaces. It still comes in, and admins see the lot as over capacity.',
      icon: free > 0 ? Icons.local_parking_rounded : Icons.warning_rounded,
      background: free > 0 ? c.pSoft : c.wSoft,
      foreground: free > 0 ? c.onPSoft : c.text,
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.icon, required this.background, required this.foreground});

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: foreground, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: dmStyle(14, FontWeight.w600, color: foreground))),
      ],
    ),
  );
}
