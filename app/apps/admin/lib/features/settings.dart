import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';

/// A-21: Staff ID prefix (with a live example), the reminder delay (SET-01; repeats every 30 min are fixed, D-045)
/// and the oldest app versions allowed (D-058), picked from the versions in use, never typed.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _prefix = TextEditingController();
  final _delay = TextEditingController();
  AppSettings? _settings;
  AppVersions? _versions;
  String? _minStaff;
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
          _minStaff = s.minStaffAppVersion;
          _minAdmin = s.minAdminAppVersion;
          _error = null;
          _prefix.text = s.staffIdPrefix;
          _delay.text = '${s.reminderDelayMinutes}';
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
    _delay.dispose();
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
            staffIdPrefix: _prefix.text,
            reminderDelayMinutes: int.parse(_delay.text),
            minStaffAppVersion: _minStaff,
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

  static String _staff(int n) => '$n staff';

  /// Asks before a new minimum locks anyone out.
  Future<bool> _confirmBlocking() async {
    final settings = _settings!;
    final versions = _versions!;
    final staff = _minStaff == settings.minStaffAppVersion ? 0 : _blocked(versions.staff, versions.staffNotSeen, _minStaff);
    final admins = _minAdmin == settings.minAdminAppVersion ? 0 : _blocked(versions.admin, versions.adminNotSeen, _minAdmin);
    if (staff + admins == 0) {
      return true;
    }
    final who = [
      if (staff > 0) '${_staff(staff)} must install DM Staff $_minStaff or newer',
      if (admins > 0) '${_admins(admins)} must install DM Admin $_minAdmin or newer',
    ].join(', and ');
    final trips = staff > 0 ? ', so a driver on a trip can\u2019t end it from an old app' : '';
    return confirmAction(
      context,
      title: 'Block older app versions?',
      message: '$who before they can use the app again. Until then the app only lets them sign out$trips.',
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

  static String _versionHelp(List<VersionUsage> inUse, int notSeen, String? minimum, String app, String Function(int) people) {
    if (minimum == null) {
      return 'Every version of $app can be used.';
    }
    final blocked = _blocked(inUse, notSeen, minimum);
    if (blocked == 0) {
      return 'Everyone uses $app $minimum or newer.';
    }
    final unseen = notSeen > 0 ? ' (${people(notSeen)} not seen on a recent app yet)' : '';
    return '${people(blocked)} blocked until they install $app $minimum or newer$unseen.';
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
    final delay = int.tryParse(_delay.text);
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
                title: 'Staff IDs',
                children: [
                  TextFormField(
                    controller: _prefix,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')), LengthLimitingTextInputFormatter(5)],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Prefix (1 to 5 letters)',
                      errorText: _error?.fieldError('staffIdPrefix'),
                      helperMaxLines: 3,
                      helperText: 'Next new staff: ${_prefix.text.toUpperCase()}${year}00001-style. Existing IDs don’t change.',
                    ),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (!RegExp(r'^[A-Za-z]{1,5}$').hasMatch(value)) {
                        return 'Use 1 to 5 letters.';
                      }
                      return value.toUpperCase() == 'ADM' ? 'ADM is reserved for admins.' : null;
                    },
                  ),
                ],
              ),
              FormSection(
                title: 'Trip reminders',
                children: [
                  NumberField(
                    controller: _delay,
                    label: 'First reminder after (minutes)',
                    min: 1,
                    max: 1440,
                    errorText: _error?.fieldError('reminderDelayMinutes'),
                    helperText: delay == null
                        ? null
                        : 'The driver is reminded ${formatDuration(Duration(minutes: delay))} after the start, then every '
                              '${settings.reminderRepeatMinutes} min. The trip shows as overdue from the first reminder.',
                  ),
                ],
              ),
              FormSection(
                title: 'App versions',
                children: [
                  Text(
                    'Older apps are blocked until the newer version is installed. Pick from the versions people use; '
                    'each app reports its version when it\u2019s used.',
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    key: const Key('minStaffAppVersion'),
                    initialValue: _minStaff,
                    isExpanded: true,
                    items: _versionItems(versions.staff, settings.minStaffAppVersion, _staff),
                    onChanged: (v) => setState(() => _minStaff = v),
                    decoration: InputDecoration(
                      labelText: 'Oldest DM Staff version allowed',
                      errorText: _error?.fieldError('minStaffAppVersion'),
                      helperMaxLines: 3,
                      helperText: _versionHelp(versions.staff, versions.staffNotSeen, _minStaff, 'DM Staff', _staff),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String?>(
                    key: const Key('minAdminAppVersion'),
                    initialValue: _minAdmin,
                    isExpanded: true,
                    // Never newer than this app, or the admin would lock themself out (the server checks too).
                    items: _versionItems(versions.admin, settings.minAdminAppVersion, _admins, atMost: AppConfig.appVersion),
                    onChanged: (v) => setState(() => _minAdmin = v),
                    decoration: InputDecoration(
                      labelText: 'Oldest DM Admin version allowed',
                      errorText: _error?.fieldError('minAdminAppVersion'),
                      helperMaxLines: 3,
                      helperText:
                          '${_versionHelp(versions.admin, versions.adminNotSeen, _minAdmin, 'DM Admin', _admins)} '
                          'Yours is ${AppConfig.appVersion}.',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
