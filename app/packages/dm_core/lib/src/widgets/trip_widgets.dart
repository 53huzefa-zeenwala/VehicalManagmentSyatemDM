import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../time/gst.dart';
import 'flow.dart';
import 'widgets.dart';

/// Read-only trip card (G-05 detail, A-04): vehicle, out from where and by whom, in to where, times, and the guard's
/// signature on trips from before D-086 when [showSignature] (DM Admin only).
class TripFactsCard extends StatelessWidget {
  const TripFactsCard({super.key, required this.trip, this.showSignature = false});

  final TripDetail trip;
  final bool showSignature;

  @override
  Widget build(BuildContext context) {
    final vehicle = trip.vehicle;
    return AppCard(
      child: Builder(builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlateBadge(vehicle.registrationNumber, large: true),
              const Spacer(),
              tripStatusBadge(trip.status, overdue: trip.isOverdue),
            ],
          ),
          const SizedBox(height: 10),
          KeyValueRow('Type', '${vehicle.category} · ${vehicle.type}'),
          KeyValueRow('Brand · model', '${vehicle.brand} ${vehicle.model}'),
          KeyValueRow('Out from', trip.originLot.name),
          if (trip.movedToOrigin) KeyValueRow('Moved from', trip.movedFromLot?.name ?? 'Not at a lot'),
          KeyValueRow('Sent out by', trip.startedBy.fullName),
          KeyValueRow('Out at', Gst.dateTime(trip.startedAtUtc)),
          if (!trip.isActive) ...[
            KeyValueRow('In to', trip.returnLot?.name ?? 'Not at a lot'),
            if (trip.endedAtUtc != null) KeyValueRow('In at', Gst.dateTime(trip.endedAtUtc!)),
            if (trip.endedBy != null)
              KeyValueRow('Ended by', trip.endedByAdmin ? '${trip.endedBy!.fullName} (admin)' : trip.endedBy!.fullName),
            if (trip.endNote != null) KeyValueRow('Reason', trip.endNote!),
          ],
          if (trip.totalSeconds != null) KeyValueRow('Time out', formatDuration(Duration(seconds: trip.totalSeconds!))),
          if (trip.isActive)
            Ticker(builder: (_, now) => KeyValueRow('Out for', formatClock(now.difference(trip.startedAtUtc)))),
          if (showSignature && trip.signatureUrl != null) ...[
            const SizedBox(height: 8),
            Text('Signature', style: context.text.bodySmall),
            const SizedBox(height: 6),
            Container(
              height: 90,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.dm.border),
              ),
              child: AuthImage(trip.signatureUrl!, fit: BoxFit.contain),
            ),
          ],
        ],
      )),
    );
  }
}

/// Non-blocking warnings from the API (e.g. LOT_FULL), shown after an action.
class WarningsBanner extends StatelessWidget {
  const WarningsBanner({super.key, required this.warnings});

  final List<Notice> warnings;

  @override
  Widget build(BuildContext context) {
    if (warnings.isEmpty) {
      return const SizedBox.shrink();
    }
    final c = context.dm;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.wSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          for (final warning in warnings)
            Row(
              children: [
                Icon(Icons.warning_rounded, color: c.warn),
                const SizedBox(width: 10),
                Expanded(child: Text(warning.message, style: dmStyle(13.5, FontWeight.w600, color: c.warn))),
              ],
            ),
        ],
      ),
    );
  }
}
