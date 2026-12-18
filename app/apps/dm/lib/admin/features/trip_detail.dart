import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';

/// A-04: a trip. Admins monitor it, and end it if it was never scanned In (D-063).
class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text('Trip #$id')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(tripProvider(id));
          await ref.read(tripProvider(id).future);
        },
        child: AsyncBody(
          value: trip,
          onRetry: () => ref.invalidate(tripProvider(id)),
          data: (t) => ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
            children: [
              if (t.isActive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: context.dm.iSoft, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Icon(Icons.visibility_rounded, color: context.dm.info, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A guard ends the trip by scanning the vehicle In at any lot. If that never happened, end it here.',
                          style: dmStyle(13, FontWeight.w600, color: context.dm.info),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TripFactsCard(trip: t, showSignature: true),
              if (t.isActive && t.nextReminderAtUtc != null) ...[
                const SizedBox(height: 8),
                Text(
                  t.isOverdue
                      ? 'Overdue: past the reminder time. Next reminder ${Gst.time(t.nextReminderAtUtc!)}.'
                      : 'First reminder at ${Gst.time(t.nextReminderAtUtc!)}.',
                  style: context.text.bodySmall,
                ),
              ],
              if (t.isActive) ...[
                const SizedBox(height: 16),
                BusyButton(
                  label: 'End trip',
                  icon: Icons.flag_rounded,
                  outlined: true,
                  onPressed: () async => context.push('/trips/$id/end'),
                ),
              ],
              const SectionLabel('Reminders sent'),
              AppCard(
                child: Builder(builder: (context) => t.reminders.isEmpty
                    ? Text('None yet.', style: context.text.bodyMedium)
                    : Column(
                        children: [
                          for (final reminder in t.reminders)
                            KeyValueRow('Reminder ${reminder.number}', Gst.dateTime(reminder.sentAtUtc)),
                        ],
                      )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reloads what shows a trip after an admin action on it. Takes the container, which outlives the screen: the
/// admin may have left it while the request ran.
void _refreshTrip(ProviderContainer container, int tripId) {
  container
    ..invalidate(tripProvider(tripId))
    ..invalidate(liveTripsProvider)
    ..invalidate(dashboardProvider);
}

/// A-04a: an admin ends a running trip that was never scanned In (D-063): a reason the guard who started it is sent,
/// and where the vehicle is: an active lot or "Not at a lot".
class AdminEndTripScreen extends ConsumerStatefulWidget {
  const AdminEndTripScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<AdminEndTripScreen> createState() => _AdminEndTripScreenState();
}

class _AdminEndTripScreenState extends ConsumerState<AdminEndTripScreen> {
  final _note = TextEditingController();

  /// The chosen place: a lot id, or [_notAtLot]. Null until chosen (no default: the admin must say where it is).
  int? _place;
  static const _notAtLot = -1;
  ApiException? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _close(TripDetail trip, List<Lot> lots) async {
    setState(() => _error = null);
    if (_note.text.trim().length < 3) {
      setState(
        () => _error = const ApiException(
          code: 'VALIDATION_FAILED',
          title: 'Check the form',
          detail: 'Enter the reason.',
          fieldErrors: {
            'note': ['Enter the reason (at least 3 characters). The guard sees it.'],
          },
        ),
      );
      return;
    }
    if (_place == null) {
      showMessage(context, 'Pick where the vehicle is now.');
      return;
    }
    final where = _place == _notAtLot
        ? 'as not at a lot'
        : 'at ${lots.where((l) => l.id == _place).firstOrNull?.name ?? 'the lot you picked'}';
    final sure = await confirmAction(
      context,
      title: 'End this trip now?',
      message:
          '${trip.vehicle.registrationNumber} is recorded $where and '
          '${trip.startedBy.fullName} is told why. This can’t be undone.',
      confirmLabel: 'End trip',
      cancelLabel: 'Back',
      danger: true,
    );
    if (!sure || !mounted) {
      return;
    }
    final lotId = _place == _notAtLot ? null : _place;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final ended = await ref.read(adminReposProvider).adminEndTrip(widget.id, note: _note.text, vehicleLotId: lotId);
      _refreshTrip(container, widget.id);
      if (mounted) {
        showMessage(
          context,
          ended.warnings.isEmpty ? 'Trip ended. ${trip.startedBy.fullName} is notified.' : ended.warnings.first.message,
        );
        context.pop();
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error);
      showSaveError(context, error, onReload: () => _refreshTrip(container, widget.id));
      if (error.code == 'LOT_INACTIVE') {
        ref.invalidate(allLotsProvider);
      } else if (!error.isConflict && error.fieldErrors.isEmpty) {
        _refreshTrip(container, widget.id); // ended meanwhile: show it as it is now
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripProvider(widget.id));
    final lots = ref.watch(activeLotsProvider);
    return AsyncBody(
      value: trip,
      onRetry: () => ref.invalidate(tripProvider(widget.id)),
      data: (t) => FlowScaffold(
        title: 'End trip',
        bottom: t.isActive
            ? BusyButton(
                label: 'End trip now',
                icon: Icons.flag_rounded,
                danger: true,
                onPressed: () => _close(t, lots.valueOrNull ?? const []),
              )
            : null,
        children: [
          if (!t.isActive)
            const EmptyView(icon: Icons.flag_rounded, title: 'Already ended', message: 'This trip has already ended.')
          else ...[
            AppCard(
              child: Builder(builder: (context) => Row(
                children: [
                  PlateBadge(t.vehicle.registrationNumber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${t.startedBy.fullName} · out from ${t.originLot.name} · since ${Gst.dateTime(t.startedAtUtc)}',
                      style: context.text.bodySmall,
                    ),
                  ),
                ],
              )),
            ),
            const SectionLabel('Reason (sent to the guard)'),
            WhiteField(child: TextField(
              controller: _note,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'e.g. Vehicle was back at the lot but never scanned In',
                errorText: _error?.fieldError('note'),
              ),
            )),
            const SectionLabel('Where is the vehicle now?'),
            AsyncBody(
              value: lots,
              onRetry: () => ref.invalidate(allLotsProvider),
              loading: const SkeletonList(count: 2, height: 60),
              data: (items) => Column(
                children: [
                  for (final lot in items) ...[
                    _PlaceOption(
                      selected: _place == lot.id,
                      title: lot.name,
                      subtitle: '${lot.total.available} free of ${lot.total.capacity}',
                      onTap: () => setState(() => _place = lot.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _PlaceOption(
                    selected: _place == _notAtLot,
                    title: 'Not at a lot',
                    subtitle: 'An admin places it later (dashboard: vehicles not at a lot)',
                    onTap: () => setState(() => _place = _notAtLot),
                  ),
                ],
              ),
            ),
            if (_error?.fieldError('vehicleLotId') != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_error!.fieldError('vehicleLotId')!, style: TextStyle(color: context.dm.dText)),
              ),
            const SizedBox(height: 8),
            Text('The trip ends now: its time counts until now.', style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _PlaceOption extends StatelessWidget {
  const _PlaceOption({required this.selected, required this.title, required this.subtitle, required this.onTap});

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    selected: selected,
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Builder(builder: (context) => Row(
      children: [
        Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: context.dm.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall),
              Text(subtitle, style: context.text.bodySmall),
            ],
          ),
        ),
      ],
    )),
  );
}
