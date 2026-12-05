import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How often the admin's live screens reload while on screen (D-065).
const liveRefreshInterval = Duration(seconds: 30);

/// Coming back into view reloads at once only when the data is at least this old, so flicking between tabs
/// doesn't fire a request each time.
const _staleOnReturn = Duration(seconds: 10);

/// When [LiveRefresh]'s data last loaded, and whether the latest reload failed (the last data stays on screen).
class LiveStatus {
  const LiveStatus({this.updatedAt, this.failing = false});

  final DateTime? updatedAt;
  final bool failing;
}

/// Keeps [provider] fresh while its screen is in view (D-065): reloads it [interval] after each load while the
/// screen shows and the app is in the foreground, and at once when it comes back into view with old data (tab
/// switch, back from another screen, app resumed). Nothing is fetched while hidden. [builder] gets the time of the
/// last load for "Updated hh:mm".
///
/// "In view" is [TickerMode]: the tab bar turns it off for the tabs not showing, and a navigator turns it off for a
/// screen once another full screen covers it. A dialog leaves it on (the screen is still visible behind it).
class LiveRefresh extends ConsumerStatefulWidget {
  const LiveRefresh({super.key, required this.provider, required this.builder, this.interval = liveRefreshInterval});

  final ProviderBase<AsyncValue<Object?>> provider;
  final Widget Function(BuildContext context, LiveStatus status) builder;
  final Duration interval;

  @override
  ConsumerState<LiveRefresh> createState() => _LiveRefreshState();
}

class _LiveRefreshState extends ConsumerState<LiveRefresh> with WidgetsBindingObserver {
  ProviderSubscription<AsyncValue<Object?>>? _subscription;
  Timer? _next;
  Timer? _staleTimer;
  bool _stale = false;
  bool _tickers = true;
  bool _foreground = true;
  bool _visible = false;
  LiveStatus _status = const LiveStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || _isForeground(lifecycle);
    _listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickers = TickerMode.of(context);
    _update();
  }

  @override
  void didUpdateWidget(LiveRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      // e.g. other report dates: a new provider, which loads on its own.
      _subscription?.close();
      _staleTimer?.cancel();
      _stale = false;
      _status = const LiveStatus();
      _listen();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.close();
    _next?.cancel();
    _staleTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Applied at once: frames stop while the app is hidden, so nothing here may wait for one.
    _foreground = _isForeground(state);
    _update();
  }

  static bool _isForeground(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive; // inactive: e.g. the shade pulled down

  void _listen() {
    _subscription = ref.listenManual<AsyncValue<Object?>>(widget.provider, (_, next) {
      if (next.isLoading) {
        return;
      }
      final failed = next.hasError;
      final status = failed
          ? LiveStatus(updatedAt: _status.updatedAt, failing: true)
          : LiveStatus(updatedAt: DateTime.now());
      if (!failed) {
        _stale = false;
        _staleTimer?.cancel();
        _staleTimer = Timer(_staleOnReturn, () => _stale = true);
      }
      _scheduleNext(); // counted from this load, so a pull or a push-triggered reload isn't followed by another
      if (mounted) {
        setState(() => _status = status);
      } else {
        _status = status;
      }
    }, fireImmediately: true);
  }

  bool get _isStale {
    final updatedAt = _status.updatedAt;
    return _status.failing ||
        _stale ||
        (updatedAt != null && DateTime.now().difference(updatedAt) >= _staleOnReturn);
  }

  void _update() {
    final visible = _foreground && _tickers;
    if (visible == _visible) {
      return;
    }
    _visible = visible;
    if (!visible) {
      _next?.cancel();
      _next = null;
      return;
    }
    if (_isStale) {
      scheduleMicrotask(_reload); // not while the widget tree is being built
    } else {
      _scheduleNext();
    }
  }

  void _scheduleNext() {
    _next?.cancel();
    _next = _visible ? Timer(widget.interval, _reload) : null;
  }

  void _reload() {
    if (!mounted || !_visible || ref.read(widget.provider).isLoading) {
      return; // hidden, or already loading: that load's result schedules the next reload
    }
    ref.invalidate(widget.provider);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _status);
}

/// "Updated 10:42", or a warning that the last reload failed and older data is showing (D-065).
class UpdatedLabel extends StatelessWidget {
  const UpdatedLabel(this.status, {super.key});

  final LiveStatus status;

  @override
  Widget build(BuildContext context) {
    final at = status.updatedAt;
    if (at == null) {
      return const SizedBox.shrink();
    }
    final time = Gst.time(at.toUtc());
    return status.failing
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 14, color: context.dm.warn),
              const SizedBox(width: 4),
              Text("Couldn't update · showing $time", style: dmStyle(12.5, FontWeight.w600, color: context.dm.warn)),
            ],
          )
        : Text('Updated $time', style: context.text.labelSmall);
  }
}
