import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../time/gst.dart';
import 'flow.dart';
import 'widgets.dart';

/// "Just now", "25 min ago", "Today 09:40", "Yesterday 18:02", "3 Dec, 18:02". Last seen is recorded at most every
/// 5 minutes, so anything newer than that reads as "Just now".
String lastSeenLabel(DateTime seenUtc, DateTime nowUtc) {
  final ago = nowUtc.difference(seenUtc);
  if (ago < const Duration(minutes: 5)) { // also a phone clock running behind the server
    return 'Just now';
  }
  if (ago < const Duration(hours: 1)) {
    return '${ago.inMinutes} min ago';
  }
  final seen = Gst.fromUtc(seenUtc);
  final now = Gst.fromUtc(nowUtc);
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(seen.year, seen.month, seen.day)).inDays;
  return switch (days) {
    0 => 'Today ${Gst.time(seenUtc)}',
    1 => 'Yesterday ${Gst.time(seenUtc)}',
    _ => Gst.dateTime(seenUtc),
  };
}

/// The sections of a profile both apps show under their own header and actions: account state, activity this month
/// and all time, and the latest trips and transfers. [own] hides "last seen" (it's now) and lock-out (never sent).
class ProfileSections extends StatelessWidget {
  const ProfileSections({
    super.key,
    required this.profile,
    required this.onOpenTrip,
    required this.onOpenTransfer,
    this.own = false,
    this.recentTrips = true,
    this.showActive = true,
  });

  final Profile profile;
  final void Function(int tripId) onOpenTrip;
  final void Function(int transferId) onOpenTransfer;
  final bool own;

  /// False where the screen lists the trips itself (the admin's staff detail, by date range).
  final bool recentTrips;

  /// False where the screen's header already shows Active / Inactive.
  final bool showActive;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Account'),
        AppCard(
          child: Column(
            children: [
              if (showActive || p.isStaff) KeyValueRow('Status', '', trailing: _status(p, showActive: showActive)),
              KeyValueRow('Member since', Gst.date(p.memberSinceUtc)),
              if (!own) KeyValueRow('Last seen', p.lastSeenAtUtc == null ? 'Not yet' : lastSeenLabel(p.lastSeenAtUtc!, DateTime.now().toUtc())),
              KeyValueRow('App version', p.appVersion ?? '—'),
              if (p.lockout case final lockout?) KeyValueRow('Sign-in', '', trailing: _signIn(lockout)),
            ],
          ),
        ),
        const SectionLabel('Activity'),
        _ActivityCard(profile: p),
        if (recentTrips) ...[
          SectionLabel(p.isStaff ? 'Latest trips' : 'Trips closed'),
          if (p.recentTrips.isEmpty)
            _None(p.isStaff ? 'No trips yet.' : 'No trips ended or cancelled yet.')
          else
            for (final trip in p.recentTrips) ...[_RecentTrip(trip: trip, onTap: () => onOpenTrip(trip.id)), const SizedBox(height: 8)],
        ],
        SectionLabel(p.isStaff ? 'Latest transfers given' : 'Transfers created'),
        if (p.recentTransfers.isEmpty)
          _None(p.isStaff ? 'No transfers given yet.' : 'No transfers created yet.')
        else
          for (final transfer in p.recentTransfers) ...[
            _RecentTransfer(transfer: transfer, showDriver: !p.isStaff, onTap: () => onOpenTransfer(transfer.id)),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  static Widget _status(Profile p, {required bool showActive}) {
    final badges = [
      if (showActive) p.isActive ? const StatusBadge('Active', tone: Tone.ok) : const StatusBadge('Inactive', tone: Tone.neutral),
      if (p.isActive && p.isStaff)
        p.isBusy ? const StatusBadge('Driving now', tone: Tone.live) : const StatusBadge('Free', tone: Tone.info),
    ];
    return _Fit(Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: badges));
  }

  static Widget _signIn(AccountLockout lockout) {
    if (lockout.lockedUntilUtc case final until?) {
      return _Fit(StatusBadge('Locked until ${Gst.time(until)}', tone: Tone.bad, icon: Icons.lock_rounded));
    }
    return _Fit(
      lockout.failedSignIns == 0
          ? const StatusBadge('OK', tone: Tone.ok)
          : StatusBadge('${lockout.failedSignIns} failed ${lockout.failedSignIns == 1 ? 'try' : 'tries'}', tone: Tone.warn),
    );
  }
}

/// Badges and plates have a fixed height and don't wrap: on a narrow phone with large text they shrink instead.
class _Fit extends StatelessWidget {
  const _Fit(this.child, {this.alignment = Alignment.centerRight});

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}

/// This month and all time side by side; what is counted depends on the role.
class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final month = profile.thisMonth;
    final all = profile.allTime;
    final rows = profile.isStaff
        ? [
            ('Trips', '${month.trips}', '${all.trips}'),
            ('Transfers driven', '${month.transfers}', '${all.transfers}'),
            ('Time driving', _hours(month.seconds), _hours(all.seconds)),
            ('Emergency requests', '${month.requests}', '${all.requests}'),
          ]
        : [
            ('Trips closed', '${month.trips}', '${all.trips}'),
            ('Transfers created', '${month.transfers}', '${all.transfers}'),
            ('Requests answered', '${month.requests}', '${all.requests}'),
          ];
    final head = context.text.labelSmall;
    final value = dmStyle(15, FontWeight.w800, tabular: true);
    // Values never wrap (e.g. "1240h 05m" on a 360 dp phone with large text): they shrink to fit instead.
    Widget cell(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: style)),
      ),
    );
    return AppCard(
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.6), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              const SizedBox.shrink(),
              ExcludeSemantics(child: cell('This month', head)),
              ExcludeSemantics(child: cell('All time', head)),
            ],
          ),
          for (final (label, thisMonth, allTime) in rows)
            TableRow(
              children: [
                Semantics(
                  label: '$label: $thisMonth this month, $allTime all time',
                  excludeSemantics: true,
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text(label, style: context.text.bodySmall)),
                ),
                ExcludeSemantics(child: cell(thisMonth, value)),
                ExcludeSemantics(child: cell(allTime, value)),
              ],
            ),
        ],
      ),
    );
  }

  /// Whole hours past 100 h, so all-time totals stay short ("1240h").
  static String _hours(int seconds) {
    if (seconds == 0) {
      return '0m';
    }
    final duration = Duration(seconds: seconds);
    return duration.inHours >= 100 ? '${duration.inHours}h' : formatDuration(duration);
  }
}

class _RecentTrip extends StatelessWidget {
  const _RecentTrip({required this.trip, required this.onTap});

  final TripSummary trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _Fit(PlateBadge(trip.currentVehicle.registrationNumber), alignment: Alignment.centerLeft)),
            const SizedBox(width: 8),
            Flexible(child: _Fit(tripStatusBadge(trip.status, overdue: trip.isOverdue))),
          ],
        ),
        const SizedBox(height: 8),
        Text('${trip.originLot.name} → ${trip.destination.label}', style: context.text.titleSmall),
        Row(
          children: [
            Expanded(
              child: Text(
                '${Gst.dateTime(trip.startedAtUtc)} · ${trip.currentStaff.fullName}',
                style: context.text.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trip.totalSeconds != null) Text(formatDuration(Duration(seconds: trip.totalSeconds!)), style: context.text.titleSmall),
          ],
        ),
      ],
    ),
  );
}

class _RecentTransfer extends StatelessWidget {
  const _RecentTransfer({required this.transfer, required this.showDriver, required this.onTap});

  final Transfer transfer;
  final bool showDriver;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    final driver = showDriver && t.driver != null ? ' · ${t.driver!.fullName}' : '';
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _Fit(PlateBadge(t.vehicle.registrationNumber), alignment: Alignment.centerLeft)),
              const SizedBox(width: 8),
              Flexible(child: _Fit(transferStatusBadge(t.status, overdue: t.isOverdue))),
            ],
          ),
          const SizedBox(height: 8),
          Text('${t.fromLot.name} → ${t.toLot.name}', style: context.text.titleSmall),
          Row(
            children: [
              Expanded(
                child: Text('${Gst.dateTime(t.createdAtUtc)}$driver', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
              ),
              if (t.drivingSeconds != null) Text(formatDuration(Duration(seconds: t.drivingSeconds!)), style: context.text.titleSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _None extends StatelessWidget {
  const _None(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: context.text.bodyMedium),
  );
}
