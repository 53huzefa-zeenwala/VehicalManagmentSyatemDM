import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../shell.dart';
import '../state.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/live_refresh.dart';
import 'live.dart';

/// A-24: the reports (RPT-02, D-072: vehicle hours, lot utilisation, trip log), on screen only (no exports, D-012).
/// Hours that cross midnight are split by GST day; running trips count up to now.
class ReportsHubScreen extends StatelessWidget {
  const ReportsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String title, String subtitle, String path) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListRow(leading: IconTile(icon, size: 40), title: title, subtitle: subtitle, onTap: () => context.push(path)),
    );
    return Scaffold(
      appBar: const TabAppBar(title: 'Reports'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
        children: [
          item(Icons.directions_car_rounded, 'Vehicle hours', 'Trips and time out per vehicle, per day', '/reports/vehicle-hours'),
          item(Icons.local_parking_rounded, 'Lot utilisation', 'Occupancy now, trips out and in', '/reports/lot-utilization'),
          item(Icons.route_rounded, 'Trip log', 'Every trip, by guard, vehicle or lot', '/reports/trip-log'),
          const SizedBox(height: 8),
          Text('Times are UAE time. Hours crossing midnight are split by day.', style: context.text.bodySmall),
        ],
      ),
    );
  }
}

/// Per-day breakdown shown when a row is expanded.
class _Days extends StatelessWidget {
  const _Days({required this.days});

  final List<DaySeconds> days;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final day in days.where((d) => d.seconds > 0))
        KeyValueRow(DateFormat('EEE d MMM').format(DateTime.parse(day.date)), formatDuration(Duration(seconds: day.seconds))),
    ],
  );
}

class _Totals extends StatelessWidget {
  const _Totals({required this.items});

  final Map<String, String> items;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Builder(builder: (context) => Row(
      children: [
        for (final e in items.entries)
          Expanded(
            child: Column(
              children: [
                Text(e.value, style: dmStyle(20, FontWeight.w800, color: context.dm.text, tabular: true)),
                Text(e.key, style: context.text.bodySmall, textAlign: TextAlign.center),
              ],
            ),
          ),
      ],
    )),
  );
}

/// R-1: vehicle hours; filters: dates (required, ≤ 366 days), lot, type.
class VehicleHoursScreen extends ConsumerStatefulWidget {
  const VehicleHoursScreen({super.key});

  @override
  ConsumerState<VehicleHoursScreen> createState() => _VehicleHoursScreenState();
}

class _VehicleHoursScreenState extends ConsumerState<VehicleHoursScreen> {
  DateRange _range = DateRange.lastDays(7);
  int? _lotId;
  int? _typeId;

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(allLotsProvider).valueOrNull ?? const [];
    final types = ref.watch(activeTypeOptionsProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle hours')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
        children: [
          DateRangeButton(range: _range, onChanged: (r) => setState(() => _range = r)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: WhiteField(child: DropdownButtonFormField<int?>(
                  initialValue: _lotId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Lot'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All lots')),
                    for (final l in lots) DropdownMenuItem(value: l.id, child: Text(l.name)),
                  ],
                  onChanged: (v) => setState(() => _lotId = v),
                )),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: WhiteField(child: DropdownButtonFormField<int?>(
                  initialValue: _typeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All types')),
                    for (final t in types) DropdownMenuItem(value: t.id, child: Text(t.label)),
                  ],
                  onChanged: (v) => setState(() => _typeId = v),
                )),
              ),
            ],
          ),
          const SizedBox(height: 12),
          KeyedFutureBuilder<VehicleHoursReport>(
            requestKey: '$_range|$_lotId|$_typeId',
            load: () => ref
                .read(adminReposProvider)
                .vehicleHours(fromGst: _range.from, toGst: _range.to, lotId: _lotId, typeId: _typeId),
            builder: (context, snapshot, retry) {
              if (snapshot.hasError) {
                return ErrorView(error: snapshot.error!, compact: true, onRetry: retry);
              }
              if (!snapshot.hasData) {
                return const SkeletonList(count: 3, height: 64);
              }
              final r = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Totals(items: {'Vehicles': '${r.vehicles}', 'Total time': formatDuration(Duration(seconds: r.totalSeconds))}),
                  const SizedBox(height: 10),
                  if (r.rows.isEmpty) const EmptyView(icon: Icons.timer_off_rounded, title: 'No time recorded', message: 'No trips in these dates.'),
                  for (final row in r.rows) ...[
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Builder(builder: (context) => ExpansionTile(
                        shape: const Border(),
                        leading: PlateBadge(row.vehicle.registrationNumber),
                        title: Text(formatDuration(Duration(seconds: row.totalSeconds)), style: context.text.titleSmall),
                        subtitle: Text('${row.trips} ${row.trips == 1 ? 'trip' : 'trips'}', style: context.text.bodySmall),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        children: [_Days(days: row.days)],
                      )),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// R-3: occupancy now per lot and every vehicle type, plus movements in the period (default today). Reloads every
/// 30 s while on screen and on pull (D-065).
class LotUtilizationScreen extends ConsumerStatefulWidget {
  const LotUtilizationScreen({super.key});

  @override
  ConsumerState<LotUtilizationScreen> createState() => _LotUtilizationScreenState();
}

class _LotUtilizationScreenState extends ConsumerState<LotUtilizationScreen> {
  DateRange? _picked;

  /// Today until the admin picks dates, so a screen left open past midnight (GST) moves on to the new day.
  DateRange get _range => _picked ?? DateRange.lastDays(1);

  @override
  Widget build(BuildContext context) {
    final provider = lotUtilizationProvider((_range.from, _range.to));
    final report = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(title: const Text('Lot utilisation')),
      body: LiveRefresh(
        provider: provider,
        builder: (context, status) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(provider);
            await ref.read(provider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
            children: [
              Row(
                children: [
                  DateRangeButton(range: _range, onChanged: (r) => setState(() => _picked = r)),
                  const Spacer(),
                  UpdatedLabel(status),
                ],
              ),
              const SizedBox(height: 12),
              AsyncBody(
                value: report,
                keepDataOnError: true,
                loading: const SkeletonList(count: 3, height: 110),
                onRetry: () => ref.invalidate(provider),
                data: (data) => data.rows.isEmpty
                    ? const EmptyView(
                        icon: Icons.local_parking_rounded,
                        title: 'No lots',
                        message: 'Add parking lots first.',
                      )
                    : Column(
                        children: [
                          for (final row in data.rows) ...[_LotUtilizationCard(row: row), const SizedBox(height: 10)],
                        ],
                      ),
              ),
              Text('Occupancy is now; trips are for the dates picked.', style: context.text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _LotUtilizationCard extends StatelessWidget {
  const _LotUtilizationCard({required this.row});

  final LotUtilizationRow row;

  @override
  Widget build(BuildContext context) => AppCard(
    flat: !row.isActive,
    onTap: () => context.push('/lots/${row.lot.id}'),
    child: Builder(builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(row.isActive ? row.lot.name : '${row.lot.name} (inactive)', style: context.text.titleMedium),
            ),
            Text(
              '${row.total.occupied} / ${row.total.capacity}',
              style: dmStyle(
                16,
                FontWeight.w800,
                color: row.total.isOverCapacity ? context.dm.danger : context.dm.text,
                tabular: true,
              ),
            ),
          ],
        ),
        if (row.byType.isNotEmpty) ...[const SizedBox(height: 8), TypeOccupancyBadges(row.byType)],
        const Divider(height: 20),
        KeyValueRow('Scanned Out here', '${row.tripsStarted}'),
        KeyValueRow('Scanned In here', '${row.tripsReturned}'),
      ],
    )),
  );
}

/// R-4: every trip (running or ended) with filters: dates, Out lot, guard (started or ended it), status; tap for the
/// trip.
class TripLogScreen extends ConsumerStatefulWidget {
  const TripLogScreen({super.key});

  @override
  ConsumerState<TripLogScreen> createState() => _TripLogScreenState();
}

class _TripLogScreenState extends ConsumerState<TripLogScreen> {
  DateRange _range = DateRange.lastDays(7);
  TripStatus? _status;
  int? _lotId;
  Guard? _guard;

  Future<void> _pickGuard() async {
    final picked = await showModalBottomSheet<Guard>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _GuardPicker(),
    );
    if (picked != null) {
      setState(() => _guard = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(allLotsProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Trip log')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    DateRangeButton(range: _range, onChanged: (r) => setState(() => _range = r)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: WhiteField(child: DropdownButtonFormField<int?>(
                        initialValue: _lotId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Out from lot'),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('All lots')),
                          for (final l in lots) DropdownMenuItem(value: l.id, child: Text(l.name)),
                        ],
                        onChanged: (v) => setState(() => _lotId = v),
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickGuard,
                        icon: const Icon(Icons.badge_rounded),
                        label: Text(_guard?.fullName ?? 'All guards', overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (_guard != null)
                      IconButton(
                        tooltip: 'All guards',
                        onPressed: () => setState(() => _guard = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ChoiceChips<TripStatus>(
                  options: const {null: 'All', TripStatus.active: 'Running', TripStatus.ended: 'Ended'},
                  selected: _status,
                  onSelected: (v) => setState(() => _status = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<TripSummary>(
              key: ValueKey('$_range|$_status|$_lotId|${_guard?.id}'),
              fetch: (page) => ref
                  .read(adminReposProvider)
                  .tripLog(
                    fromGst: _range.from,
                    toGst: _range.to,
                    status: _status,
                    lotId: _lotId,
                    guardId: _guard?.id,
                    page: page,
                  ),
              empty: const EmptyView(icon: Icons.route_rounded, title: 'No trips', message: 'No trips match these filters.'),
              itemBuilder: (context, trip) => TripRow(trip: trip),
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks a guard (active or not: old trips keep their guard) for the trip log filter.
class _GuardPicker extends ConsumerStatefulWidget {
  const _GuardPicker();

  @override
  ConsumerState<_GuardPicker> createState() => _GuardPickerState();
}

class _GuardPickerState extends ConsumerState<_GuardPicker> {
  String _search = '';

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .85,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 8),
          child: SearchField(hint: 'Name, Guard ID or mobile', onChanged: (v) => setState(() => _search = v)),
        ),
        Expanded(
          child: PagedListView<Guard>(
            key: ValueKey(_search),
            fetch: (page) => ref.read(adminReposProvider).guards(search: _search, page: page),
            empty: const EmptyView(icon: Icons.badge_rounded, title: 'No guards found', message: 'Try another name or Guard ID.'),
            itemBuilder: (context, g) => ListRow(
              leading: Avatar(name: g.fullName, photoUrl: g.photoUrl, size: 42),
              title: g.fullName,
              subtitle: '${g.loginId} · ${g.lot?.name ?? 'No lot'}',
              trailing: g.isActive ? null : activeBadge(false),
              onTap: () => Navigator.of(context).pop(g),
            ),
          ),
        ),
      ],
    ),
  );
}
