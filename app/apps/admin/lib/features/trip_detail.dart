import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';
import 'transfers.dart' show pickDriver;

/// A-04: a trip. Admins monitor it, end it if the driver forgot (D-063), and answer the driver's emergency request
/// (D-064).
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
          data: (t) {
            final open = t.openRequest;
            final answered = t.requests.where((r) => !r.isOpen).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 24),
              children: [
                if (open != null) ...[
                  TripRequestCard(request: open, actions: _RequestActions(trip: t, request: open)),
                  const SizedBox(height: 12),
                ] else if (t.isActive) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: context.dm.iSoft, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Icon(Icons.visibility_rounded, color: context.dm.info, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'The driver ends the trip in the staff app. If they forgot, end it here.',
                            style: dmStyle(13, FontWeight.w600, color: context.dm.info),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TripFactsCard(trip: t),
                if (t.isActive && t.nextReminderAtUtc != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.isOverdue
                        ? 'Overdue: past the reminder time. Next reminder ${Gst.time(t.nextReminderAtUtc!)}.'
                        : 'First reminder at ${Gst.time(t.nextReminderAtUtc!)}.',
                    style: context.text.bodySmall,
                  ),
                ],
                const SectionLabel('Timeline'),
                AppCard(child: SegmentTimeline(segments: t.segments)),
                if (t.isActive) ...[
                  const SizedBox(height: 16),
                  BusyButton(
                    label: 'End trip',
                    icon: Icons.flag_rounded,
                    outlined: true,
                    onPressed: () async => context.push('/trips/$id/end'),
                  ),
                ],
                if (answered.isNotEmpty) ...[
                  const SectionLabel('Emergency requests'),
                  for (final request in answered) ...[TripRequestCard(request: request), const SizedBox(height: 10)],
                ],
                const SectionLabel('Reminders sent'),
                AppCard(
                  child: t.reminders.isEmpty
                      ? Text('None yet.', style: context.text.bodyMedium)
                      : Column(
                          children: [
                            for (final reminder in t.reminders)
                              KeyValueRow('Reminder ${reminder.number}', Gst.dateTime(reminder.sentAtUtc)),
                          ],
                        ),
                ),
              ],
            );
          },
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

/// The admin's answer to an open request (D-064): do what the driver asked, or decline with a note.
class _RequestActions extends ConsumerWidget {
  const _RequestActions({required this.trip, required this.request});

  final TripDetail trip;
  final TripRequestInfo request;

  Future<void> _changeDriver(BuildContext context, WidgetRef ref) async {
    final picked = await pickDriver(context, current: trip.currentStaff.id, freeOnly: true);
    if (picked == null || !context.mounted) {
      return;
    }
    final sure = await confirmAction(
      context,
      title: 'Give the trip to ${picked.fullName}?',
      message:
          '${picked.fullName} becomes the driver of ${trip.currentVehicle.registrationNumber} from now on. '
          'Both drivers are notified.',
      confirmLabel: 'Change driver',
      cancelLabel: 'Back',
    );
    if (!sure || !context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () => ref.read(adminReposProvider).changeTripDriver(request.id, newDriverId: picked.id),
      (_) => '${picked.fullName} now drives it. Both drivers are notified.',
    );
  }

  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final note = await askText(
      context,
      title: 'Decline the request?',
      message: 'The trip keeps running. ${trip.currentStaff.fullName} is sent your note.',
      label: 'Note for the driver',
      action: 'Decline',
      emptyMessage: 'Enter a note (at least 3 characters).',
      minLength: 3,
      maxLength: 500,
      multiline: true,
    );
    if (note == null || !context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () => ref.read(adminReposProvider).dismissTripRequest(request.id, note: note),
      (_) => 'Request declined. ${request.requestedBy.fullName} is notified.',
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<TripDetail> Function() action,
    String Function(TripDetail result) done,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final result = await action();
      _refreshTrip(container, trip.id);
      if (context.mounted) {
        showMessage(context, done(result));
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        showSaveError(context, error, onReload: () => _refreshTrip(container, trip.id));
      }
      if (!error.isConflict) {
        _refreshTrip(container, trip.id); // answered by another admin, trip closed, driver now busy: show the current state
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cancel = request.kind == TripRequestKind.cancelRide;
    return Row(
      children: [
        Expanded(
          child: BusyButton(
            label: cancel ? 'Cancel trip' : 'Change driver',
            icon: cancel ? Icons.cancel_rounded : Icons.swap_horiz_rounded,
            danger: cancel,
            onPressed: () async => cancel
                ? context.push('/trips/${trip.id}/requests/${request.id}/cancel')
                : _changeDriver(context, ref),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BusyButton(label: 'Decline', icon: Icons.block_rounded, outlined: true, onPressed: () => _dismiss(context, ref)),
        ),
      ],
    );
  }
}

/// A-04a: an admin closes a running trip now. Ending it when the driver forgot (D-063: a reason the driver is sent), or
/// cancelling it as the driver asked in an emergency request (D-064, [requestId]: a cancel reason and note). Either way
/// the admin says where the vehicle is: an active lot or "Not at a lot".
class AdminEndTripScreen extends ConsumerStatefulWidget {
  const AdminEndTripScreen({super.key, required this.id, this.requestId});

  final int id;

  /// The driver's cancel request being answered; null = end a forgotten trip.
  final int? requestId;

  @override
  ConsumerState<AdminEndTripScreen> createState() => _AdminEndTripScreenState();
}

class _AdminEndTripScreenState extends ConsumerState<AdminEndTripScreen> {
  final _note = TextEditingController();
  CancelCategory? _category;

  /// The chosen place: a lot id, or [_notAtLot]. Null until chosen (no default: the admin must say where it is).
  int? _place;
  static const _notAtLot = -1;
  ApiException? _error;

  bool get _cancelling => widget.requestId != null;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _close(TripDetail trip, List<Lot> lots) async {
    setState(() => _error = null);
    if (_note.text.trim().length < 3) {
      setState(
        () => _error = ApiException(
          code: 'VALIDATION_FAILED',
          title: 'Check the form',
          detail: 'Enter the reason.',
          fieldErrors: {
            'note': ['${_cancelling ? 'Enter a note' : 'Enter the reason'} (at least 3 characters). The driver sees it.'],
          },
        ),
      );
      return;
    }
    if (_cancelling && _category == null) {
      showMessage(context, 'Pick the cancel reason.');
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
      title: _cancelling ? 'Cancel this trip now?' : 'End this trip now?',
      message:
          '${trip.currentVehicle.registrationNumber} is recorded $where and '
          '${trip.currentStaff.fullName} is told why. This can’t be undone.',
      confirmLabel: _cancelling ? 'Cancel trip' : 'End trip',
      cancelLabel: 'Back',
      danger: true,
    );
    if (!sure || !mounted) {
      return;
    }
    final lotId = _place == _notAtLot ? null : _place;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final repos = ref.read(adminReposProvider);
      final closed = _cancelling
          ? await repos.cancelTripByRequest(widget.requestId!, category: _category!, note: _note.text, vehicleLotId: lotId)
          : await repos.adminEndTrip(widget.id, note: _note.text, vehicleLotId: lotId);
      _refreshTrip(container, widget.id);
      if (mounted) {
        final done = _cancelling ? 'Trip cancelled.' : 'Trip ended.';
        showMessage(
          context,
          closed.warnings.isEmpty ? '$done ${trip.currentStaff.fullName} is notified.' : closed.warnings.first.message,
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
        _refreshTrip(container, widget.id); // closed or answered meanwhile: show it as it is now
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripProvider(widget.id));
    final lots = ref.watch(activeLotsProvider);
    final title = _cancelling ? 'Cancel trip' : 'End trip';
    return AsyncBody(
      value: trip,
      onRetry: () => ref.invalidate(tripProvider(widget.id)),
      data: (t) {
        final stillOpen = t.isActive && (!_cancelling || t.openRequest?.id == widget.requestId);
        return FlowScaffold(
          title: title,
          bottom: stillOpen
              ? BusyButton(
                  label: _cancelling ? 'Cancel trip now' : 'End trip now',
                  icon: _cancelling ? Icons.cancel_rounded : Icons.flag_rounded,
                  danger: true,
                  onPressed: () => _close(t, lots.valueOrNull ?? const []),
                )
              : null,
          children: [
            if (!stillOpen)
              EmptyView(
                icon: Icons.flag_rounded,
                title: t.isActive ? 'Already answered' : 'Already closed',
                message: t.isActive
                    ? 'This request has already been answered.'
                    : 'This trip has already ended or been cancelled.',
              )
            else ...[
              AppCard(
                child: Row(
                  children: [
                    PlateBadge(t.currentVehicle.registrationNumber),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('${t.currentStaff.fullName} · since ${Gst.dateTime(t.startedAtUtc)}', style: context.text.bodySmall),
                    ),
                  ],
                ),
              ),
              if (_cancelling) ...[
                if (t.openRequest case final request?) ...[
                  const SizedBox(height: 10),
                  KeyValueRow('Driver’s reason', request.reason),
                ],
                const SectionLabel('Cancel reason'),
                ChoiceChips<CancelCategory>(
                  options: const {
                    CancelCategory.driver: 'Driver',
                    CancelCategory.vehicle: 'Vehicle',
                    CancelCategory.technical: 'Technical',
                    CancelCategory.other: 'Other',
                  },
                  selected: _category,
                  onSelected: (value) => setState(() => _category = value),
                ),
              ],
              SectionLabel(_cancelling ? 'Note (sent to the driver)' : 'Reason (sent to the driver)'),
              TextField(
                controller: _note,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: _cancelling
                      ? 'e.g. Cancelled as asked; vehicle collected from the site'
                      : 'e.g. Vehicle was back at the lot; driver forgot to end the trip',
                  errorText: _error?.fieldError('note'),
                ),
              ),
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
              Text(
                _cancelling ? 'The trip stops now: its hours still count until now.' : 'The trip ends now: its hours count until now.',
                style: context.text.bodySmall,
              ),
            ],
          ],
        );
      },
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
    child: Row(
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
    ),
  );
}
