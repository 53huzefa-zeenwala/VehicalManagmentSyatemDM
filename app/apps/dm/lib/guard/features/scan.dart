import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'vehicle.dart';

/// What was scanned: the QR token from the sticker, or a registration number typed by hand.
class ScanResult {
  const ScanResult.qr(String value) : qr = value, registration = null;

  const ScanResult.registration(String value) : registration = value, qr = null;

  final String? qr;
  final String? registration;
}

/// Where the scanner for [direction] is.
String scanPath(ScanDirection direction) => switch (direction) {
  ScanDirection.goingOut => '/home/scan-out',
  ScanDirection.comingIn => '/home/scan-in',
};

/// G-01 Vehicle out / Vehicle in (Home tiles, D-093): the camera, for vehicles going one way. A vehicle that
/// can only go the other way isn't opened; the guard is told which to use. G-01b when the guard has no lot yet.
class ScanScreen extends ConsumerWidget {
  const ScanScreen({super.key, required this.direction});

  final ScanDirection direction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lot = ref.watch(meProvider.select((me) => me.lot));
    return Scaffold(
      appBar: AppBar(title: Text(direction == ScanDirection.goingOut ? 'Vehicle out' : 'Vehicle in')),
      body: lot == null ? const Center(child: NoLotView()) : _Scanner(lot: lot, direction: direction),
    );
  }
}

class _Scanner extends ConsumerStatefulWidget {
  const _Scanner({required this.lot, required this.direction});

  final LotRef lot;
  final ScanDirection direction;

  @override
  ConsumerState<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends ConsumerState<_Scanner> with WidgetsBindingObserver {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode], autoStart: false);

  GoRouter? _router;
  bool _onScreen = false;
  bool _appActive = true;
  bool _busy = false;
  bool _typing = false;

  /// The camera runs only while this tab is the screen in front and the app is in use. Start and stop are run one
  /// at a time, since the controller refuses a start while one is in progress.
  bool _wantCamera = false;
  bool _cameraBusy = false;

  /// The code just handled is ignored for a moment after coming back, so the sticker still in view doesn't reopen it.
  String? _lastValue;
  DateTime _ignoreUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// Steady read (D-087): a code acts only once it has stayed in view for [_steadyRead]; a different code restarts the
  /// wait, and a code not seen for [_lostAfter] (the camera reports every ~250 ms while it sees one) is dropped.
  static const _steadyRead = Duration(milliseconds: 1500);
  static const _lostAfter = Duration(milliseconds: 700);
  String? _candidate;
  DateTime _candidateSeen = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _settle;

  /// Set when the camera still isn't running a few seconds after it should have (e.g. access denied earlier and
  /// Android no longer asks), so the screen explains it instead of staying black.
  bool _cameraLate = false;
  Timer? _cameraCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.of(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router..routerDelegate.addListener(_onRouteChanged);
      _onRouteChanged();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _cameraCheck?.cancel();
    _settle?.cancel();
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The first start shows the camera permission prompt, which makes the app inactive: don't stop the camera
    // before access is granted, or it would ask again. Coming back (e.g. from Settings) always tries again.
    final active = state == AppLifecycleState.resumed;
    if (!active && !_controller.value.hasCameraPermission) {
      return;
    }
    _appActive = active;
    _updateCamera();
  }

  void _onRouteChanged() {
    final onScreen = _router!.routerDelegate.currentConfiguration.uri.path == scanPath(widget.direction);
    if (onScreen == _onScreen) {
      return;
    }
    _onScreen = onScreen;
    _clearCandidate();
    if (onScreen) {
      _ignoreUntil = DateTime.now().add(const Duration(milliseconds: 2500));
    }
    _updateCamera();
  }

  void _updateCamera() {
    _wantCamera = _onScreen && _appActive;
    _cameraCheck?.cancel();
    _cameraLate = false;
    if (_wantCamera) {
      _cameraCheck = Timer(const Duration(seconds: 4), () {
        if (mounted && !_controller.value.isRunning) {
          setState(() => _cameraLate = true);
        }
      });
    }
    if (!_cameraBusy) {
      unawaited(_applyCamera());
    }
  }

  Future<void> _applyCamera() async {
    _cameraBusy = true;
    try {
      while (mounted) {
        final want = _wantCamera;
        if (want != _controller.value.isRunning) {
          try {
            await (want ? _controller.start() : _controller.stop());
          } on MobileScannerException {
            // Shown from the controller's error state (below).
          }
        }
        if (want == _wantCamera) {
          return;
        }
      }
    } finally {
      _cameraBusy = false;
    }
  }

  void _onDetect(BarcodeCapture capture) {
    final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull?.trim();
    if (value == null || value.isEmpty || _busy || _typing || !_onScreen) {
      return;
    }
    if (value == _lastValue && DateTime.now().isBefore(_ignoreUntil)) {
      return;
    }
    _candidateSeen = DateTime.now();
    if (value != _candidate) {
      _settle?.cancel();
      _settle = Timer(_steadyRead, _onSettled);
      setState(() => _candidate = value);
    }
  }

  /// [_steadyRead] after a code first appeared: open it if it is still in view, else forget it.
  void _onSettled() {
    final value = _candidate;
    final stillSeen = DateTime.now().difference(_candidateSeen) < _lostAfter;
    _clearCandidate();
    if (value != null && stillSeen && mounted && _onScreen && !_busy && !_typing) {
      unawaited(_open(ScanResult.qr(value)));
    }
  }

  void _clearCandidate() {
    _settle?.cancel();
    _settle = null;
    if (_candidate != null && mounted) {
      setState(() => _candidate = null);
    }
  }

  Future<void> _typeRegistration() async {
    _typing = true;
    final value = await showDialog<String>(context: context, builder: (_) => const _RegistrationDialog());
    _typing = false;
    if (value != null && value.trim().isNotEmpty && mounted) {
      await _open(ScanResult.registration(value.trim()));
    }
  }

  /// Looks the vehicle up and opens Vehicle details (G-02 Out / G-04 In).
  Future<void> _open(ScanResult scan) async {
    setState(() => _busy = true);
    _lastValue = scan.qr;
    try {
      final lookup = await ref.read(reposProvider).lookupVehicle(qr: scan.qr, registration: scan.registration);
      if (mounted && lookup.direction != widget.direction) {
        final registration = lookup.vehicle.registrationNumber;
        _ignoreUntil = DateTime.now().add(const Duration(seconds: 3));
        showMessage(
          context,
          lookup.isComingIn
              ? '$registration is already out. Use Vehicle in to bring it in.'
              : "$registration isn't out. Use Vehicle out to send it out.",
        );
      } else if (mounted) {
        await HapticFeedback.mediumImpact();
        if (mounted) {
          unawaited(context.push('/vehicle', extra: VehicleArgs(lookup: lookup, scan: scan)));
        }
      }
    } on ApiException catch (error) {
      // An unknown sticker stays in view: don't repeat the same error for it straight away.
      _ignoreUntil = DateTime.now().add(const Duration(seconds: 3));
      if (error.code == 'GUARD_HAS_NO_LOT' || error.code == 'LOT_INACTIVE') {
        unawaited(ref.read(sessionProvider.notifier).refreshMe());
      }
      if (mounted) {
        showError(context, error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: const Color(0xFF0B1112),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              // Camera problems are explained above the viewfinder (below), so the message is never hidden.
              errorBuilder: (context, error) => const SizedBox.shrink(),
            ),
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) {
                final error = state.error;
                if (error == null && (state.isRunning || !_cameraLate)) {
                  return const SizedBox.shrink();
                }
                return Align(
                  alignment: const Alignment(0, -0.2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      error == null || error.errorCode == MobileScannerErrorCode.permissionDenied
                          ? 'Camera access is off. Allow it for DM in Settings, or type the registration number below.'
                          : 'The camera could not start. Type the registration number below.',
                      textAlign: TextAlign.center,
                      style: dmStyle(15, FontWeight.w600, color: Colors.white),
                    ),
                  ),
                );
              },
            ),
            Center(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  border: Border.all(color: c.primary, width: 3),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: _busy
                    ? const Center(child: CircularProgressIndicator(color: Colors.white))
                    : _candidate != null
                    ? _ReadingIndicator(key: ValueKey(_candidate), duration: _steadyRead)
                    : null,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _LotChip(name: widget.lot.name),
                        const Spacer(),
                        _GlassButton(
                          icon: Icons.flashlight_on_rounded,
                          tooltip: 'Torch',
                          onPressed: () => unawaited(_controller.toggleTorch()),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.white.withValues(alpha: .2)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.direction == ScanDirection.goingOut ? 'Scan a vehicle going out' : 'Scan a vehicle coming in',
                            textAlign: TextAlign.center,
                            style: dmStyle(16, FontWeight.w700, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.direction == ScanDirection.goingOut
                                ? 'You start its trip on the next screen.'
                                : 'You end its trip on the next screen.',
                            textAlign: TextAlign.center,
                            style: dmStyle(13, FontWeight.w500, color: Colors.white.withValues(alpha: .75)),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              side: BorderSide(color: Colors.white.withValues(alpha: .5)),
                            ),
                            onPressed: _busy ? null : _typeRegistration,
                            icon: const Icon(Icons.keyboard_rounded),
                            label: const Text('Type registration number'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Reading…" with a ring that fills over [duration] while a code is held in view (D-087).
class _ReadingIndicator extends StatelessWidget {
  const _ReadingIndicator({super.key, required this.duration});

  final Duration duration;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: duration,
          builder: (context, value, _) => SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 5,
              color: Colors.white,
              backgroundColor: Colors.white24,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text('Reading… hold steady', style: dmStyle(14, FontWeight.w700, color: Colors.white)),
      ],
    ),
  );
}

class _LotChip extends StatelessWidget {
  const _LotChip({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 150),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.local_parking_rounded, size: 16, color: Colors.white),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: dmStyle(13, FontWeight.w700, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// G-01b: every Out and In is recorded at the guard's lot, so there is nothing to scan until an admin sets it. Shown on
/// Home and on Scan.
class NoLotView extends ConsumerWidget {
  const NoLotView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    padding: const EdgeInsets.all(DmSize.gutter),
    child: EmptyView(
      icon: Icons.local_parking_rounded,
      title: 'No lot set for you yet',
      message: 'Every Out and In is recorded at your lot. Ask an admin to set it, then tap Check again.',
      action: BusyButton(
        label: 'Check again',
        icon: Icons.refresh_rounded,
        onPressed: () => ref.read(sessionProvider.notifier).refreshMe(),
      ),
    ),
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white.withValues(alpha: .16),
      foregroundColor: Colors.white,
      fixedSize: const Size(46, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    icon: Icon(icon),
  );
}

class _RegistrationDialog extends StatefulWidget {
  const _RegistrationDialog();

  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<_RegistrationDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registration number'),
    content: WhiteField(child: TextField(
      controller: _text,
      autofocus: true,
      textAlignVertical: TextAlignVertical.center,
      textCapitalization: TextCapitalization.characters,
      maxLength: 30,
      decoration: const InputDecoration(hintText: 'e.g. DXB-A-12345', counterText: ''),
      onSubmitted: (value) => Navigator.of(context).pop(value),
    )),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      TextButton(onPressed: () => Navigator.of(context).pop(_text.text), child: const Text('Continue')),
    ],
  );
}
