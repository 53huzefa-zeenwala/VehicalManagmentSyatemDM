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
/// and all time, and the latest trips. [own] hides "last seen" (it's now) and lock-out (never sent).
class ProfileSections extends StatelessWidget {
  const ProfileSections({
    super.key,
    required this.profile,
    this.onOpenTrip,
    this.own = false,
    this.showActive = true,
  });

  final Profile profile;

  /// Opens a trip from the latest-trips list. Null leaves the list out (DM Guard's own Profile, D-079).
  final void Function(int tripId)? onOpenTrip;
  final bool own;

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
              if (showActive) KeyValueRow('Status', '', trailing: _Fit(_status(p))),
              if (p.isGuard) KeyValueRow('Lot', p.lot?.name ?? 'Not set'),
              KeyValueRow('Member since', Gst.date(p.memberSinceUtc)),
              if (!own) KeyValueRow('Last seen', p.lastSeenAtUtc == null ? 'Not yet' : lastSeenLabel(p.lastSeenAtUtc!, DateTime.now().toUtc())),
              KeyValueRow('App version', p.appVersion ?? '—'),
              if (p.lockout case final lockout?) KeyValueRow('Sign-in', '', trailing: _signIn(lockout)),
            ],
          ),
        ),
        const SectionLabel('Activity'),
        _ActivityCard(profile: p),
        if (onOpenTrip case final open?) ...[
          SectionLabel(p.isGuard ? 'Latest trips' : 'Trips ended'),
          if (p.recentTrips.isEmpty)
            _None(p.isGuard ? 'No trips yet.' : 'No trips ended yet.')
          else
            for (final trip in p.recentTrips) ...[_RecentTrip(trip: trip, onTap: () => open(trip.id)), const SizedBox(height: 8)],
        ],
      ],
    );
  }

  static Widget _status(Profile p) =>
      p.isActive ? const StatusBadge('Active', tone: Tone.ok) : const StatusBadge('Inactive', tone: Tone.neutral);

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
    final rows = [
      if (profile.isGuard) ('Trips started', '${month.started}', '${all.started}'),
      ('Trips ended', '${month.ended}', '${all.ended}'),
    ];
    final value = dmStyle(15, FontWeight.w800, tabular: true);
    // Values never wrap (large counts on a 360 dp phone with large text): they shrink to fit instead.
    Widget cell(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: style)),
      ),
    );
    return AppCard(
      child: Builder(builder: (context) => Table(
        columnWidths: const {0: FlexColumnWidth(1.6), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              const SizedBox.shrink(),
              ExcludeSemantics(child: cell('This month', context.text.labelSmall)),
              ExcludeSemantics(child: cell('All time', context.text.labelSmall)),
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
      )),
    );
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
    child: Builder(builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _Fit(PlateBadge(trip.vehicle.registrationNumber), alignment: Alignment.centerLeft)),
            const SizedBox(width: 8),
            Expanded(child: _Fit(tripStatusBadge(trip.status, overdue: trip.isOverdue))),
          ],
        ),
        const SizedBox(height: 8),
        Text('${trip.originLot.name} → ${trip.returnLot?.name ?? (trip.isActive ? 'out' : 'Not at a lot')}', style: context.text.titleSmall),
        Row(
          children: [
            Expanded(
              child: Text(
                '${Gst.dateTime(trip.startedAtUtc)} · ${trip.startedBy.fullName}',
                style: context.text.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trip.totalSeconds != null) Text(formatDuration(Duration(seconds: trip.totalSeconds!)), style: context.text.titleSmall),
          ],
        ),
      ],
    )),
  );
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
