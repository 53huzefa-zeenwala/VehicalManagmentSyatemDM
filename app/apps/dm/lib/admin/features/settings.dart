import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';

/// A-21: Guard ID prefix (with a live example), how trip reminders work (fixed: from the end of the day, D-069) and
/// the oldest app versions allowed (D-058), picked from the versions in use, never typed.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _prefix = TextEditingController();
  AppSettings? _settings;
  AppVersions? _versions;
  String? _minGuard;
  String? _minAdmin;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repos = ref.read(adminReposProvider);
      final s = await repos.settings();
      final versions = await repos.appVersions();
      if (mounted) {
        setState(() {
          _settings = s;
          _versions = versions;
          _minGuard = s.minGuardAppVersion;
          _minAdmin = s.minAdminAppVersion;
          _error = null;
          _prefix.text = s.guardIdPrefix;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error);
      }
    }
  }

  @override
  void dispose() {
    _prefix.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate() || !await _confirmBlocking()) {
      return;
    }
    try {
      final saved = await ref
          .read(adminReposProvider)
          .updateSettings(
            guardIdPrefix: _prefix.text,
            minGuardAppVersion: _minGuard,
            minAdminAppVersion: _minAdmin,
            rowVersion: _settings!.rowVersion,
          );
      ref.invalidate(settingsProvider);
      if (mounted) {
        setState(() => _settings = saved);
        showMessage(context, 'Settings saved.');
        context.pop();
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error);
        showSaveError(context, error, onReload: _load);
      }
    }
  }

  /// People who would be blocked: on an older version, or not seen on an app that reports its version.
  static int _blocked(List<VersionUsage> inUse, int notSeen, String? minimum) => minimum == null
      ? 0
      : notSeen + inUse.where((u) => compareAppVersions(u.version, minimum) < 0).fold(0, (sum, u) => sum + u.people);

  static String _admins(int n) => n == 1 ? '1 admin' : '$n admins';

  static String _guards(int n) => n == 1 ? '1 guard' : '$n guards';

  /// Asks before a new minimum locks anyone out.
  Future<bool> _confirmBlocking() async {
    final settings = _settings!;
    final versions = _versions!;
    final guards = _minGuard == settings.minGuardAppVersion ? 0 : _blocked(versions.guard, versions.guardNotSeen, _minGuard);
    final admins = _minAdmin == settings.minAdminAppVersion ? 0 : _blocked(versions.admin, versions.adminNotSeen, _minAdmin);
    if (guards + admins == 0) {
      return true;
    }
    final who = [
      if (guards > 0) '${_guards(guards)} must install DM $_minGuard or newer',
      if (admins > 0) '${_admins(admins)} must install DM $_minAdmin or newer',
    ].join(', and ');
    return confirmAction(
      context,
      title: 'Block older app versions?',
      message: '$who before they can use the app again. Until then the app only lets them sign out.',
      confirmLabel: 'Block older versions',
      danger: true,
    );
  }

  /// "No minimum", then the versions in use (newest first) with how many people use each.
  static List<DropdownMenuItem<String?>> _versionItems(
    List<VersionUsage> inUse,
    String? saved,
    String Function(int) people, {
    String? atMost,
  }) {
    final options = [
      for (final u in inUse)
        if (atMost == null || compareAppVersions(u.version, atMost) <= 0) u,
      if (saved != null && !inUse.any((u) => u.version == saved)) VersionUsage(version: saved, people: 0),
    ]..sort((a, b) => compareAppVersions(b.version, a.version));
    return [
      const DropdownMenuItem(value: null, child: Text('No minimum (any version)')),
      for (final u in options) DropdownMenuItem(value: u.version, child: Text('${u.version}  \u00b7  ${people(u.people)}')),
    ];
  }

  static String _versionHelp(List<VersionUsage> inUse, int notSeen, String? minimum, String Function(int) people) {
    if (minimum == null) {
      return 'Every version of DM can be used.';
    }
    final blocked = _blocked(inUse, notSeen, minimum);
    if (blocked == 0) {
      return 'Everyone uses DM $minimum or newer.';
    }
    final unseen = notSeen > 0 ? ' (${people(notSeen)} not seen on a recent app yet)' : '';
    return '${people(blocked)} blocked until they install DM $minimum or newer$unseen.';
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final versions = _versions;
    if (settings == null || versions == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: _error == null ? const SkeletonList(count: 2) : ErrorView(error: _error!, onRetry: _load),
      );
    }
    final year = (Gst.today().year % 100).toString().padLeft(2, '0');
    return FlowScaffold(
      title: 'Settings',
      bottom: BusyButton(label: 'Save', onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormSection(
                title: 'Guard IDs',
                children: [
                  WhiteField(child: TextFormField(
                    controller: _prefix,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')), LengthLimitingTextInputFormatter(5)],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Prefix (1 to 5 letters)',
                      errorText: _error?.fieldError('guardIdPrefix'),
                      helperMaxLines: 3,
                      helperText: 'Next new guard: ${_prefix.text.toUpperCase()}${year}00001-style. Existing IDs don’t change.',
                    ),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (!RegExp(r'^[A-Za-z]{1,5}$').hasMatch(value)) {
                        return 'Use 1 to 5 letters.';
                      }
                      return value.toUpperCase() == 'ADM' ? 'ADM is reserved for admins.' : null;
                    },
                  )),
                ],
              ),
              FormSection(
                title: 'Trip reminders',
                children: [
                  Builder(builder: (context) => Text(
                    'A trip still open at midnight (GST) after the day it started is overdue. From then admins are '
                    'alerted every ${settings.reminderRepeatMinutes} min until it ends.',
                    style: context.text.bodyMedium,
                  )),
                ],
              ),
              FormSection(
                title: 'App versions',
                children: [
                  Builder(builder: (context) => Text(
                    'Older apps are blocked until the newer version is installed. Pick from the versions people use; '
                    'each app reports its version when it\u2019s used.',
                    style: context.text.bodySmall,
                  )),
                  const SizedBox(height: 12),
                  WhiteField(child: DropdownButtonFormField<String?>(
                    key: const Key('minGuardAppVersion'),
                    initialValue: _minGuard,
                    isExpanded: true,
                    items: _versionItems(versions.guard, settings.minGuardAppVersion, _guards),
                    onChanged: (v) => setState(() => _minGuard = v),
                    decoration: InputDecoration(
                      labelText: 'Oldest DM version allowed for guards',
                      errorText: _error?.fieldError('minGuardAppVersion'),
                      helperMaxLines: 3,
                      helperText: _versionHelp(versions.guard, versions.guardNotSeen, _minGuard, _guards),
                    ),
                  )),
                  const SizedBox(height: 14),
                  WhiteField(child: DropdownButtonFormField<String?>(
                    key: const Key('minAdminAppVersion'),
                    initialValue: _minAdmin,
                    isExpanded: true,
                    // Never newer than this app, or the admin would lock themself out (the server checks too).
                    items: _versionItems(versions.admin, settings.minAdminAppVersion, _admins, atMost: AppConfig.appVersion),
                    onChanged: (v) => setState(() => _minAdmin = v),
                    decoration: InputDecoration(
                      labelText: 'Oldest DM version allowed for admins',
                      errorText: _error?.fieldError('minAdminAppVersion'),
                      helperMaxLines: 3,
                      helperText:
                          '${_versionHelp(versions.admin, versions.adminNotSeen, _minAdmin, _admins)} '
                          'Yours is ${AppConfig.appVersion}.',
                    ),
                  )),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
