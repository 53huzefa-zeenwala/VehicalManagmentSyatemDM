import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../shell.dart';
import '../state.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/live_refresh.dart';

enum LiveView { trips, transfers, parking }

/// Which Live view is showing; other tabs can switch it (e.g. the dashboard's "See all").
final liveViewProvider = StateProvider<LiveView>((ref) => LiveView.trips);

/// Opens the Live tab on [view].
void showLiveTab(BuildContext context, LiveView view) {
  ProviderScope.containerOf(context).read(liveViewProvider.notifier).state = view;
  context.go('/live');
}

/// A-02 / A-03: everything moving now. Trips (overdue first, timers ticking on the phone), open transfers, and
/// Parking: every lot with its vehicles (D-065). The view on screen reloads every 30 s, on return and on pull.
class LiveScreen extends ConsumerWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(liveViewProvider);
    return Scaffold(
      appBar: TabAppBar(
        title: 'Live',
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, 0, DmSize.gutter, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<LiveView>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: LiveView.trips, label: Text('Trips'), icon: Icon(Icons.route_rounded)),
                  ButtonSegment(
                    value: LiveView.transfers,
                    label: Text('Transfers'),
                    icon: Icon(Icons.local_shipping_rounded),
                  ),
                  ButtonSegment(
                    value: LiveView.parking,
                    label: Text('Parking'),
                    icon: Icon(Icons.local_parking_rounded),
                  ),
                ],
                selected: {view},
                onSelectionChanged: (value) => ref.read(liveViewProvider.notifier).state = value.first,
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: view == LiveView.transfers
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/transfers/new');
                ref.invalidate(openTransfersProvider);
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('New transfer'),
            )
          : null,
      body: switch (view) {
        LiveView.trips => const _LiveTrips(),
        LiveView.transfers => const _LiveTransfers(),
        LiveView.parking => const _LiveParking(),
      },
    );
  }
}

class _LiveTrips extends ConsumerWidget {
  const _LiveTrips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(liveTripsProvider);
    final filter = ref.watch(liveFilterProvider);
    final lots = ref.watch(allLotsProvider).valueOrNull ?? const [];
    final types = ref.watch(activeTypeOptionsProvider).valueOrNull ?? const [];
    return LiveRefresh(
      provider: liveTripsProvider,
      builder: (context, status) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(liveTripsProvider);
          await ref.read(liveTripsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: filter.lotId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Started from'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All lots')),
                      for (final lot in lots) DropdownMenuItem(value: lot.id, child: Text(lot.name)),
                    ],
                    onChanged: (value) =>
                        ref.read(liveFilterProvider.notifier).state = LiveFilter(lotId: value, typeId: filter.typeId),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: filter.typeId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Vehicle type'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All types')),
                      for (final type in types) DropdownMenuItem(value: type.id, child: Text(type.label)),
                    ],
                    onChanged: (value) =>
                        ref.read(liveFilterProvider.notifier).state = LiveFilter(lotId: filter.lotId, typeId: value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AsyncBody(
              value: trips,
              keepDataOnError: true,
              onRetry: () => ref.invalidate(liveTripsProvider),
              data: (items) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${items.length} running', style: context.text.labelMedium)),
                      UpdatedLabel(status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (items.isEmpty)
                    const EmptyView(
                      icon: Icons.route_rounded,
                      title: 'No trips running',
                      message: 'Trips show here while they run.',
                    )
                  else
                    for (final trip in items) ...[TripRow(trip: trip), const SizedBox(height: 8)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A trip in a list: plate, driver, route, and a ticking timer while it runs.
class TripRow extends StatelessWidget {
  const TripRow({super.key, required this.trip});

  final TripSummary trip;

  @override
  Widget build(BuildContext context) {
    final running = trip.status == TripStatus.active;
    return AppCard(
      onTap: () => context.push('/trips/${trip.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlateBadge(trip.currentVehicle.registrationNumber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${trip.currentVehicle.category} · ${trip.currentVehicle.type}',
                  style: context.text.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              tripStatusBadge(trip.status, overdue: trip.isOverdue),
            ],
          ),
          if (trip.hasOpenRequest) ...[
            const SizedBox(height: 8),
            const StatusBadge('Emergency request', tone: Tone.bad, icon: Icons.sos_rounded),
          ],
          const SizedBox(height: 8),
          Text(trip.currentStaff.fullName, style: context.text.titleSmall),
          Text('${trip.originLot.name} → ${trip.destination.label}', style: context.text.bodySmall),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(Gst.dateTime(trip.startedAtUtc), style: context.text.labelSmall),
              if (trip.segmentCount > 1) ...[
                const SizedBox(width: 8),
                Text(
                  '· ${trip.segmentCount - 1} change${trip.segmentCount > 2 ? 's' : ''}',
                  style: context.text.labelSmall,
                ),
              ],
              if (trip.endedByAdmin) ...[
                const SizedBox(width: 8),
                Text(
                  trip.status == TripStatus.cancelled ? '· cancelled by admin' : '· ended by admin',
                  style: context.text.labelSmall,
                ),
              ],
              const Spacer(),
              if (running)
                Ticker(
                  builder: (_, now) => Text(
                    formatClock(now.difference(trip.startedAtUtc)),
                    style: dmStyle(15, FontWeight.w800, color: trip.isOverdue ? context.dm.danger : context.dm.text, tabular: true),
                  ),
                )
              else if (trip.totalSeconds != null)
                Text(formatDuration(Duration(seconds: trip.totalSeconds!)), style: context.text.titleSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiveTransfers extends ConsumerWidget {
  const _LiveTransfers();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = ref.watch(openTransfersProvider);
    return LiveRefresh(
      provider: openTransfersProvider,
      builder: (context, status) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(openTransfersProvider);
          await ref.read(openTransfersProvider.future);
        },
        child: AsyncBody(
          value: transfers,
          keepDataOnError: true,
          onRetry: () => ref.invalidate(openTransfersProvider),
          data: (data) {
            final (waiting, onTheWay) = data;
            if (waiting.isEmpty && onTheWay.isEmpty) {
              return ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 0),
                    child: Align(alignment: Alignment.centerRight, child: UpdatedLabel(status)),
                  ),
                  const EmptyView(
                    icon: Icons.local_shipping_rounded,
                    title: 'No open transfers',
                    message: 'Create a transfer to move a vehicle between lots, and choose who drives it.',
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 96),
              children: [
                Align(alignment: Alignment.centerRight, child: UpdatedLabel(status)),
                if (onTheWay.isNotEmpty) ...[
                  SectionLabel('On the way (${onTheWay.length})'),
                  for (final t in onTheWay) ...[TransferRow(transfer: t), const SizedBox(height: 8)],
                ],
                if (waiting.isNotEmpty) ...[
                  SectionLabel('Waiting to depart (${waiting.length})'),
                  for (final t in waiting) ...[TransferRow(transfer: t), const SizedBox(height: 8)],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A transfer in a list: plate, route, status, driver and driving time.
class TransferRow extends StatelessWidget {
  const TransferRow({super.key, required this.transfer});

  final Transfer transfer;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    return AppCard(
      onTap: () => context.push('/transfers/${t.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlateBadge(t.vehicle.registrationNumber),
              const Spacer(),
              transferStatusBadge(t.status, overdue: t.isOverdue),
            ],
          ),
          const SizedBox(height: 8),
          Text('${t.fromLot.name} → ${t.toLot.name}', style: context.text.titleSmall),
          Row(
            children: [
              Expanded(
                child: Text(
                  t.driver == null ? 'Created ${Gst.dateTime(t.createdAtUtc)}' : 'Driver ${t.driver!.fullName}',
                  style: context.text.bodySmall,
                ),
              ),
              if (t.status == TransferStatus.inTransit && t.departedAtUtc != null)
                Ticker(
                  builder: (_, now) =>
                      Text(formatClock(now.difference(t.departedAtUtc!)), style: dmStyle(14, FontWeight.w800, tabular: true)),
                )
              else if (t.drivingSeconds != null)
                Text(formatDuration(Duration(seconds: t.drivingSeconds!)), style: context.text.titleSmall),
            ],
          ),
        ],
      ),
    );
  }
}

/// Parking (D-065): every lot with its occupancy per vehicle type and the vehicles counted there, then vehicles out on
/// a trip and vehicles not at any lot. Tap a lot to list its vehicles.
class _LiveParking extends ConsumerStatefulWidget {
  const _LiveParking();

  @override
  ConsumerState<_LiveParking> createState() => _LiveParkingState();
}

class _LiveParkingState extends ConsumerState<_LiveParking> {
  final _open = <int>{};

  @override
  Widget build(BuildContext context) {
    final parking = ref.watch(parkingProvider);
    return LiveRefresh(
      provider: parkingProvider,
      builder: (context, status) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(parkingProvider);
          await ref.read(parkingProvider.future);
        },
        child: AsyncBody(
          value: parking,
          keepDataOnError: true,
          onRetry: () => ref.invalidate(parkingProvider),
          data: (p) => ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusBadge('${p.onTrip.length} on a trip', tone: Tone.live, icon: Icons.route_rounded),
                        StatusBadge('${p.inTransfer} in transfer', tone: Tone.info, icon: Icons.local_shipping_rounded),
                        if (p.notAtLot.isNotEmpty)
                          StatusBadge(
                            '${p.notAtLot.length} not at a lot',
                            tone: Tone.warn,
                            icon: Icons.wrong_location_rounded,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  UpdatedLabel(status),
                ],
              ),
              if (p.lots.isEmpty)
                const EmptyView(icon: Icons.local_parking_rounded, title: 'No lots', message: 'Add parking lots first.')
              else ...[
                const SectionLabel('Lots'),
                AppCard(
                  child: LotFillSummary(
                    lots: [
                      for (final lot in p.lots.where((l) => l.isActive))
                        LotFill(
                          lotId: lot.lot.id,
                          name: lot.lot.name,
                          occupied: lot.total.occupied,
                          capacity: lot.total.capacity,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                for (final lot in p.lots) ...[
                  _ParkingLotCard(
                    lot: lot,
                    open: _open.contains(lot.lot.id),
                    onToggle: () =>
                        setState(() => _open.contains(lot.lot.id) ? _open.remove(lot.lot.id) : _open.add(lot.lot.id)),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (p.onTrip.isNotEmpty) ...[
                SectionLabel('On a trip (${p.onTrip.length})'),
                AppCard(
                  child: Column(children: [for (final v in p.onTrip) _ParkingVehicleRow(vehicle: v)]),
                ),
              ],
              if (p.notAtLot.isNotEmpty) ...[
                SectionLabel('Not at a lot (${p.notAtLot.length})'),
                AppCard(
                  child: Column(children: [for (final v in p.notAtLot) _ParkingVehicleRow(vehicle: v)]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ParkingLotCard extends StatelessWidget {
  const _ParkingLotCard({required this.lot, required this.open, required this.onToggle});

  final ParkingLotView lot;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final total = lot.total;
    final free = total.available;
    return AppCard(
      flat: !lot.isActive,
      onTap: onToggle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lot.isActive ? lot.lot.name : '${lot.lot.name} (inactive)',
                  style: context.text.titleMedium,
                ),
              ),
              Text(
                total.capacity > 0
                    ? '${total.occupied} / ${total.capacity} · ${fillPercent(total.occupied / total.capacity)}'
                    : '${total.occupied} / ${total.capacity}',
                style: dmStyle(
                  16,
                  FontWeight.w800,
                  color: total.capacity > 0
                      ? fillColor(context.dm, total.occupied / total.capacity, isFull: total.isFull)
                      : context.dm.text,
                  tabular: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CapacityBar(fill: total.fill, isFull: total.isFull),
          const SizedBox(height: 6),
          Text(
            free < 0 ? '${-free} over capacity' : '$free free',
            style: dmStyle(13, FontWeight.w700, color: free < 0 ? context.dm.danger : context.dm.text3),
          ),
          if (lot.byType.isNotEmpty) ...[const SizedBox(height: 8), TypeOccupancyBadges(lot.byType)],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  lot.vehicles.isEmpty
                      ? 'No vehicles recorded here'
                      : '${lot.vehicles.length} ${lot.vehicles.length == 1 ? 'vehicle' : 'vehicles'} here',
                  style: context.text.labelMedium,
                ),
              ),
              if (lot.vehicles.isNotEmpty)
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: context.dm.text3),
            ],
          ),
          if (open)
            for (final v in lot.vehicles) _ParkingVehicleRow(vehicle: v),
        ],
      ),
    );
  }
}

/// A vehicle in the Parking view: plate, type, and what it is doing (trip, transfer) or its status.
class _ParkingVehicleRow extends StatelessWidget {
  const _ParkingVehicleRow({required this.vehicle});

  final ParkingVehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final activity = vehicle.activity;
    final (String? detail, Widget? badge, String target) = switch (activity) {
      ParkingActivity(kind: ParkingActivityKind.trip) => (
        '${activity.driver ?? ''} · to ${activity.place} · since ${_since(activity.sinceUtc)}',
        activity.isOverdue
            ? const StatusBadge('Overdue', tone: Tone.bad)
            : const StatusBadge('On trip', tone: Tone.live),
        '/trips/${activity.id}',
      ),
      ParkingActivity(kind: ParkingActivityKind.transferOnTheWay) => (
        'On the way to ${activity.place}${activity.driver == null ? '' : ' · ${activity.driver}'}',
        activity.isOverdue
            ? const StatusBadge('Overdue', tone: Tone.bad)
            : const StatusBadge('On the way', tone: Tone.info),
        '/transfers/${activity.id}',
      ),
      ParkingActivity(kind: ParkingActivityKind.transferWaiting) => (
        'Transfer to ${activity.place}${activity.driver == null ? '' : ' · ${activity.driver}'}',
        const StatusBadge('Waiting', tone: Tone.neutral),
        '/transfers/${activity.id}',
      ),
      null => (
        null,
        switch (vehicle.status) {
          VehicleStatus.underMaintenance => const StatusBadge('Maintenance', tone: Tone.warn),
          VehicleStatus.inactive => const StatusBadge('Inactive', tone: Tone.neutral),
          _ => null,
        },
        '/vehicles/${vehicle.id}',
      ),
    };
    return InkWell(
      onTap: () => context.push(target),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PlateBadge(vehicle.registrationNumber),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${vehicle.category} · ${vehicle.type}',
                    style: context.text.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail != null)
                    Text(detail, style: context.text.labelSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 8), badge],
          ],
        ),
      ),
    );
  }
}

/// "14:05" today (GST), "4 Dec, 14:05" otherwise.
String _since(DateTime utc) => Gst.date(utc) == Gst.date(DateTime.now().toUtc()) ? Gst.time(utc) : Gst.dateTime(utc);
