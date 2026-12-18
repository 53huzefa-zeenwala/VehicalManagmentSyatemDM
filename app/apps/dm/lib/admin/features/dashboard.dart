import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../shell.dart';
import '../state.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/live_refresh.dart';
import 'live.dart';

/// A-01: today's figures (GST day), how full the lots are (D-070), trips per hour, then what needs attention. Reloads every 30 s while on screen,
/// on return to the tab and on pull (D-065).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(dashboardProvider)
      ..invalidate(unreadCountProvider);
    await ref.read(dashboardProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: const TabAppBar(title: 'Dashboard'),
      body: LiveRefresh(
        provider: dashboardProvider,
        builder: (context, status) => RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: AsyncBody(
            value: dashboard,
            keepDataOnError: true,
            onRetry: () => ref.invalidate(dashboardProvider),
            data: (d) => ListView(
              padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
              children: [
                Text('Hello, ${me.firstName}', style: context.text.headlineSmall),
                Text('Today · ${Gst.date(DateTime.now().toUtc())}', style: context.text.bodyMedium),
                const SizedBox(height: 2),
                UpdatedLabel(status),
                const SizedBox(height: DmSize.gap),
                _LiveHero(dashboard: d),
                const SizedBox(height: DmSize.gap),
                _TilePair(
                  KpiTile(label: 'Trips today', value: '${d.tripsToday}', icon: Icons.route_rounded),
                  KpiTile(
                    label: 'Time out today',
                    value: formatDuration(Duration(seconds: d.secondsOutToday)),
                    icon: Icons.timer_rounded,
                    tone: Tone.info,
                  ),
                ),
                const SizedBox(height: 12),
                _TilePair(
                  KpiTile(
                    label: 'Free spaces',
                    value: '${d.freeSpaces}',
                    icon: Icons.local_parking_rounded,
                    tone: Tone.neutral,
                    onTap: () => context.push('/lots'),
                  ),
                  KpiTile(
                    label: 'Overdue now',
                    value: '${d.needsAttention.overdueTrips}',
                    icon: Icons.warning_rounded,
                    tone: d.needsAttention.overdueTrips > 0 ? Tone.bad : Tone.neutral,
                    onTap: () => showLiveTab(context, LiveView.trips),
                  ),
                ),
                if (d.lotFill.isNotEmpty) ...[
                  const SectionLabel('Lot spaces'),
                  LotSpacesCard(
                    lots: d.lotFill,
                    maxRows: 5,
                    onTap: (_) => showLiveTab(context, LiveView.parking),
                    onSeeAll: () => showLiveTab(context, LiveView.parking),
                  ),
                ],
                const SectionLabel('Trips started per hour (today)'),
                AppCard(
                  child: BarChart(
                    values: [for (final h in d.tripsPerHourToday) h.trips],
                    labels: [for (final h in d.tripsPerHourToday) h.hour.toString().padLeft(2, '0')],
                  ),
                ),
                const SectionLabel('Needs attention'),
                _NeedsAttention(attention: d.needsAttention),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveHero extends StatelessWidget {
  const _LiveHero({required this.dashboard});

  final Dashboard dashboard;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(DmSize.rHero),
      onTap: () => showLiveTab(context, LiveView.trips),
      child: Ink(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(gradient: context.dm.hero, borderRadius: BorderRadius.circular(DmSize.rHero)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('On a trip now', style: dmStyle(14, FontWeight.w600, color: Colors.white70)),
                  Text(
                    '${dashboard.onTripNow}',
                    style: dmStyle(44, FontWeight.w800, color: Colors.white, tabular: true, spacing: -1),
                  ),
                  Text('Open Live', style: dmStyle(13, FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
            const Illustration('truck', height: 80, color: Colors.white24),
          ],
        ),
      ),
    ),
  );
}

class _NeedsAttention extends StatelessWidget {
  const _NeedsAttention({required this.attention});

  final NeedsAttention attention;

  @override
  Widget build(BuildContext context) {
    final a = attention;
    final lotsOver = a.lotsOverCapacity.map((row) => row.lot.id).toSet().length;
    if (a.isEmpty) {
      return const AppCard(
        child: EmptyView(icon: Icons.task_alt_rounded, title: 'All clear', message: 'Nothing needs your attention right now.'),
      );
    }
    return Column(
      children: [
        if (a.overdueTrips > 0)
          _AttentionGroup(
            icon: Icons.warning_rounded,
            tone: Tone.bad,
            title: '${a.overdueTrips} overdue ${a.overdueTrips == 1 ? 'trip' : 'trips'}',
            onAll: () => showLiveTab(context, LiveView.trips),
            children: [
              for (final trip in a.overdueTripList)
                ListRow(
                  flat: true,
                  leading: PlateBadge(trip.vehicle.registrationNumber),
                  title: trip.startedBy.fullName,
                  subtitle: 'Since ${Gst.dateTime(trip.startedAtUtc)} · out from ${trip.originLot.name}',
                  onTap: () => context.push('/trips/${trip.id}'),
                ),
            ],
          ),
        if (a.vehiclesNotAtLot > 0)
          _AttentionGroup(
            icon: Icons.wrong_location_rounded,
            tone: Tone.warn,
            title: '${a.vehiclesNotAtLot} ${a.vehiclesNotAtLot == 1 ? 'vehicle' : 'vehicles'} not at a lot',
            onAll: () => context.push('/vehicles?notAtLot=true'),
            children: [
              for (final vehicle in a.vehiclesNotAtLotList)
                ListRow(
                  flat: true,
                  leading: PlateBadge(vehicle.registrationNumber),
                  title: '${vehicle.category} · ${vehicle.type}',
                  subtitle: 'Place it at a lot',
                  onTap: () => context.push('/vehicles/${vehicle.id}'),
                ),
            ],
          ),
        if (a.lotsOverCapacity.isNotEmpty)
          _AttentionGroup(
            icon: Icons.local_parking_rounded,
            tone: Tone.warn,
            title: '$lotsOver ${lotsOver == 1 ? 'lot' : 'lots'} over capacity',
            children: [
              for (final row in a.lotsOverCapacity)
                ListRow(
                  flat: true,
                  title: row.type == null ? row.lot.name : '${row.lot.name} · ${row.type}',
                  subtitle: row.type == null
                      ? '${row.occupied} parked, room for ${row.capacity}'
                      : '${row.category} · ${row.type}: ${row.occupied} parked, room for ${row.capacity}',
                  onTap: () => context.push('/lots/${row.lot.id}'),
                ),
            ],
          ),
        if (a.guardsWithoutLot > 0)
          _AttentionGroup(
            icon: Icons.badge_rounded,
            tone: Tone.warn,
            title: '${a.guardsWithoutLot} ${a.guardsWithoutLot == 1 ? 'guard' : 'guards'} without a lot',
            onAll: () => context.push('/guards'),
            children: [
              for (final guard in a.guardsWithoutLotList)
                ListRow(
                  flat: true,
                  leading: Avatar(name: guard.fullName, photoUrl: guard.photoUrl, size: 36),
                  title: guard.fullName,
                  subtitle: '${guard.loginId} · can’t scan until given a lot',
                  onTap: () => context.push('/guards/${guard.id}'),
                ),
            ],
          ),
      ],
    );
  }
}

/// Two tiles side by side, as tall as the taller one needs, so large text or a narrow phone never cuts a label.
class _TilePair extends StatelessWidget {
  const _TilePair(this.left, this.right);

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    ),
  );
}

class _AttentionGroup extends StatelessWidget {
  const _AttentionGroup({required this.icon, required this.tone, required this.title, required this.children, this.onAll});

  final IconData icon;
  final Tone tone;
  final String title;
  final List<Widget> children;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AppCard(
      child: Builder(builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon, tone: tone, size: 36),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: context.text.titleSmall)),
              if (onAll != null) TextButton(onPressed: onAll, child: const Text('See all')),
            ],
          ),
          for (final child in children) ...[const SizedBox(height: 8), child],
        ],
      )),
    ),
  );
}
