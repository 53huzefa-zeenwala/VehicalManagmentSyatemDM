import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// Screen for a form or a step-by-step flow: back, title, optional stepper, scrollable body, action pinned at the
/// bottom.
class FlowScaffold extends StatelessWidget {
  const FlowScaffold({
    super.key,
    required this.title,
    required this.children,
    this.step,
    this.totalSteps,
    this.bottom,
    this.onBack,
    this.actions,
  });

  final String title;
  final int? step;
  final int? totalSteps;
  final List<Widget> children;
  final Widget? bottom;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      ),
      title: Text(step == null ? title : '$title · Step $step of $totalSteps'),
      actions: actions,
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (step != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 8),
              child: StepperBar(step: step!, total: totalSteps!),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(DmSize.gutter, step == null ? DmSize.pageTop : 8, DmSize.gutter, DmSize.gutter),
              children: children,
            ),
          ),
          if (bottom != null)
            Padding(padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 16), child: bottom),
        ],
      ),
    ),
  );
}

/// Primary action that shows progress while [onPressed] runs and can't be double-tapped.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.outlined = false,
  });

  final String label;
  final IconData? icon;
  final bool danger;
  final bool outlined;

  /// Null disables the button.
  final Future<void> Function()? onPressed;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final onPressed = widget.onPressed == null || _busy
        ? null
        : () async {
            setState(() => _busy = true);
            try {
              await widget.onPressed!();
            } finally {
              if (mounted) {
                setState(() => _busy = false);
              }
            }
          };
    final icon = _busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: widget.outlined ? DmColors.light.primary : null),
          )
        : Icon(widget.icon ?? Icons.check_rounded);
    if (widget.outlined) {
      return OutlinedButton.icon(
        style: widget.danger ? OutlinedButton.styleFrom(foregroundColor: DmColors.light.dText) : null,
        onPressed: onPressed,
        icon: icon,
        label: Text(widget.label),
      );
    }
    return FilledButton.icon(
      style: widget.danger ? FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white) : null,
      onPressed: onPressed,
      icon: icon,
      label: Text(widget.label),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: trailing == null
        ? Text(text, style: context.text.labelMedium)
        : Row(children: [Expanded(child: Text(text, style: context.text.labelMedium)), trailing!]),
  );
}

Widget vehicleStatusBadge(VehicleStatus status) => switch (status) {
  VehicleStatus.available => const StatusBadge('Available', tone: Tone.ok, icon: Icons.check_circle_rounded),
  VehicleStatus.active => const StatusBadge('On the road', tone: Tone.live, icon: Icons.radio_button_checked_rounded),
  VehicleStatus.inactive => const StatusBadge('Inactive', tone: Tone.neutral, icon: Icons.block_rounded),
  VehicleStatus.underMaintenance => const StatusBadge('Maintenance', tone: Tone.warn, icon: Icons.build_rounded),
};

Widget tripStatusBadge(TripStatus status, {bool overdue = false}) => switch (status) {
  TripStatus.active when overdue => const StatusBadge('Overdue', tone: Tone.bad, icon: Icons.warning_rounded),
  TripStatus.active => const StatusBadge('Live', tone: Tone.live, icon: Icons.radio_button_checked_rounded),
  TripStatus.ended => const StatusBadge('Ended', tone: Tone.ok, icon: Icons.task_alt_rounded),
};

/// Android back on a tab scaffold (D-076): on any other tab it goes to the first one; on the first it asks before
/// closing the app. Screens pushed on top still close normally, since only the tab scaffold is wrapped.
class ConfirmExit extends StatelessWidget {
  const ConfirmExit({
    super.key,
    required this.appName,
    required this.onFirstTab,
    required this.goToFirstTab,
    required this.child,
  });

  final String appName;
  final bool onFirstTab;
  final VoidCallback goToFirstTab;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) {
        return;
      }
      if (!onFirstTab) {
        goToFirstTab();
        return;
      }
      final quit = await confirmAction(
        context,
        title: 'Quit $appName?',
        message: 'You stay signed in.',
        confirmLabel: 'Quit',
        cancelLabel: 'Stay',
      );
      if (quit) {
        await SystemNavigator.pop();
      }
    },
    // Each tab has its own navigator, which reports "can't pop" whenever its history changes. With predictive back
    // (Android 16+) that tells Android to close the app itself on back, skipping this scope. The scaffold always
    // handles back, so report that instead.
    child: NotificationListener<NavigationNotification>(
      onNotification: (notification) {
        if (notification.canHandlePop) {
          return false;
        }
        const NavigationNotification(canHandlePop: true).dispatch(context);
        return true;
      },
      child: child,
    ),
  );
}

/// The context to open a dialog with: it then always follows the app's theme, also when opened from a white card, which
/// has the light theme inside (D-090).
BuildContext dialogContext(BuildContext context) => Navigator.of(context, rootNavigator: true).context;

/// Asks before a consequential action; returns true when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: dialogContext(context),
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(cancelLabel)),
        TextButton(
          style: danger ? TextButton.styleFrom(foregroundColor: context.dm.dText) : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
