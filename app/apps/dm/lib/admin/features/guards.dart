import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';

/// A-16 list: guards with their lot, search by name, Guard ID or mobile; filter by status and lot.
class GuardsScreen extends ConsumerStatefulWidget {
  const GuardsScreen({super.key});

  @override
  ConsumerState<GuardsScreen> createState() => _GuardsScreenState();
}

class _GuardsScreenState extends ConsumerState<GuardsScreen> {
  String _search = '';
  bool? _active = true;
  int? _lotId;
  int _version = 0;

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) {
      setState(() => _version++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(allLotsProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Guards')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open('/guards/new'),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add guard'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 8),
            child: Column(
              children: [
                SearchField(hint: 'Name, Guard ID or mobile', onChanged: (v) => setState(() => _search = v)),
                const SizedBox(height: 10),
                ChoiceChips<bool>(
                  options: const {true: 'Active', false: 'Inactive', null: 'All'},
                  selected: _active,
                  onSelected: (v) => setState(() => _active = v),
                ),
                const SizedBox(height: 10),
                WhiteField(child: DropdownButtonFormField<int?>(
                  initialValue: _lotId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Lot'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All lots')),
                    for (final l in lots) DropdownMenuItem(value: l.id, child: Text(l.name)),
                  ],
                  onChanged: (v) => setState(() => _lotId = v),
                )),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<Guard>(
              key: ValueKey('$_search|$_active|$_lotId|$_version'),
              padding: const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 96),
              fetch: (page) => ref.read(adminReposProvider).guards(search: _search, isActive: _active, lotId: _lotId, page: page),
              empty: const EmptyView(
                icon: Icons.badge_rounded,
                title: 'No guards',
                message: 'Add your guards. Each gets a Guard ID and a password to sign in to DM.',
              ),
              itemBuilder: (context, g) => ListRow(
                leading: Avatar(name: g.fullName, photoUrl: g.photoUrl, size: 42),
                title: g.fullName,
                subtitle: '${g.loginId} · ${g.lot?.name ?? 'No lot'}',
                trailing: !g.isActive
                    ? activeBadge(false)
                    : g.lot == null
                    ? const StatusBadge('No lot', tone: Tone.warn, icon: Icons.wrong_location_rounded)
                    : null,
                onTap: () => _open('/guards/${g.id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A-16 detail: photo, details, lot; status, last seen, app version, sign-in state, activity this month and all
/// time, latest trips (roadmap part 6); edit, reset password, (de)activate.
class GuardDetailScreen extends ConsumerStatefulWidget {
  const GuardDetailScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<GuardDetailScreen> createState() => _GuardDetailScreenState();
}

class _GuardDetailScreenState extends ConsumerState<GuardDetailScreen> {
  int get id => widget.id;

  /// Safe after an await: does nothing once the screen is gone.
  void _reload() {
    if (!mounted) {
      return;
    }
    ref.invalidate(guardProvider(id));
    ref.invalidate(guardProfileProvider(id));
  }

  Future<void> _toggleActive(Guard s) async {
    final sure = await confirmAction(
      context,
      title: s.isActive ? 'Deactivate ${s.fullName}?' : 'Activate ${s.fullName}?',
      message: s.isActive
          ? 'They are signed out at once and can’t sign in until you activate them again. Their trips stay.'
          : 'They can sign in to DM again.',
      confirmLabel: s.isActive ? 'Deactivate' : 'Activate',
      danger: s.isActive,
    );
    if (!sure) {
      return;
    }
    try {
      await ref.read(adminReposProvider).setGuardActive(id, isActive: !s.isActive, rowVersion: s.rowVersion);
      _reload();
      if (mounted) {
        showMessage(context, s.isActive ? 'Deactivated.' : 'Activated.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showSaveError(context, error, onReload: _reload);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final guard = ref.watch(guardProvider(id));
    final profile = ref.watch(guardProfileProvider(id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guard'),
        actions: [
          if (guard.hasValue)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () async {
                await context.push('/guards/$id/edit');
                _reload();
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await Future.wait([ref.read(guardProvider(id).future), ref.read(guardProfileProvider(id).future).then((_) {}, onError: (_) {})]);
        },
        child: AsyncBody(
          value: guard,
          onRetry: _reload,
          data: (s) => ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
            children: [
              Row(
                children: [
                  PhotoEditor(
                    photoUrl: s.photoUrl,
                    size: 96,
                    placeholder: Avatar(name: s.fullName, size: 60),
                    upload: (bytes) async {
                      await ref.read(adminReposProvider).uploadGuardPhoto(id, bytes);
                      _reload();
                    },
                    remove: () async {
                      await ref.read(adminReposProvider).removeGuardPhoto(id);
                      _reload();
                    },
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.fullName, style: context.text.titleLarge),
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: () => copyText(context, s.loginId, what: 'Guard ID copied'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(s.loginId, style: dmStyle(15, FontWeight.w700, color: context.dm.primary, tabular: true)),
                              const SizedBox(width: 4),
                              Icon(Icons.copy_rounded, size: 16, color: context.dm.primary),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        activeBadge(s.isActive),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  children: [
                    KeyValueRow('Mobile', s.mobile),
                    if (s.email != null) KeyValueRow('Email', s.email!),
                  ],
                ),
              ),
              // The lot itself shows under Account (profile); a guard without one can't scan (D-072).
              if (s.lot == null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: context.dm.wSoft, borderRadius: BorderRadius.circular(16)),
                  child: Text(
                    'No lot set: this guard can’t scan vehicles until you edit them and pick their lot.',
                    style: dmStyle(13.5, FontWeight.w600, color: context.dm.warn),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                    onPressed: () => showResetPassword(
                      context,
                      name: s.fullName,
                      reset: (password) async {
                        await ref.read(adminReposProvider).resetGuardPassword(id, password);
                        // The reset updates the account (new rowVersion): reload before any further edit.
                        _reload();
                      },
                    ),
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('Reset password'),
                  ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                    style: s.isActive ? OutlinedButton.styleFrom(foregroundColor: DmColors.light.dText) : null,
                    onPressed: () => _toggleActive(s),
                    icon: Icon(s.isActive ? Icons.block_rounded : Icons.check_circle_rounded),
                    label: Text(s.isActive ? 'Deactivate' : 'Activate'),
                  ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: DmColors.light.dText),
                onPressed: () async {
                  final deleted = await confirmDelete(
                    context,
                    name: s.fullName,
                    message: 'They are signed out at once and can’t sign in again. Their past trips still show their name.',
                    delete: () => ref.read(adminReposProvider).deleteGuard(id),
                  );
                  if (deleted && context.mounted) {
                    context.pop();
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Delete guard'),
              ),
              switch (profile) {
                AsyncValue(:final value?) => ProfileSections(
                  profile: value,
                  showActive: false, // the header shows it
                  onOpenTrip: (tripId) => context.push('/trips/$tripId'),
                ),
                AsyncValue(:final error?) => ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(guardProfileProvider(id))),
                _ => const SkeletonList(count: 2, height: 70),
              },
            ],
          ),
        ),
      ),
    );
  }
}

/// Sets a new password for someone else (guard or admin). Shows it once with Copy, so the admin can pass it on.
Future<void> showResetPassword(BuildContext context, {required String name, required Future<void> Function(String) reset}) async {
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  final password = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('New password for $name'),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WhiteField(child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'New password', helperText: '8 to 128 characters'),
              validator: passwordValidator,
            )),
            const SizedBox(height: 8),
            Text('This also unlocks the account and signs them out everywhere.', style: context.text.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.of(context).pop(controller.text);
            }
          },
          child: const Text('Reset'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (password == null || !context.mounted) {
    return;
  }
  try {
    await reset(password);
    if (context.mounted) {
      await showCredentials(context, title: 'Password reset', loginId: null, password: password);
    }
  } on ApiException catch (error) {
    if (context.mounted) {
      showError(context, error);
    }
  }
}

/// Shows sign-in details once (new account or reset), with Copy.
Future<void> showCredentials(BuildContext context, {required String title, required String? loginId, required String password}) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Give these to the person. They can change the password after signing in.'),
            const SizedBox(height: 12),
            if (loginId != null) KeyValueRow('ID', loginId),
            KeyValueRow('Password', password),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => copyText(
              context,
              loginId == null ? password : 'ID: $loginId\nPassword: $password',
              what: 'Copied',
            ),
            child: const Text('Copy'),
          ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
        ],
      ),
    );

/// A-16 form: photo (D-068), name, mobile, email, the lot they work at (D-072); on create also the first password.
/// The Guard ID is generated.
class GuardFormScreen extends ConsumerStatefulWidget {
  const GuardFormScreen({super.key, this.id});

  final int? id;

  @override
  ConsumerState<GuardFormScreen> createState() => _GuardFormScreenState();
}

class _GuardFormScreenState extends ConsumerState<GuardFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  int? _lotId;
  Guard? _existing;
  PhotoChoice? _photo;
  ApiException? _error;
  bool _loaded = false;

  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      _loaded = true;
    }
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(adminReposProvider).guard(widget.id!);
      if (!mounted) {
        return;
      }
      setState(() {
        _existing = s;
        _name.text = s.fullName;
        _mobile.text = s.mobile;
        _email.text = s.email ?? '';
        _lotId = s.lot?.id;
        _loaded = true;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _mobile, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) {
      return;
    }
    final repos = ref.read(adminReposProvider);
    try {
      if (_isEdit) {
        await repos.updateGuard(
          widget.id!,
          fullName: _name.text,
          mobile: _mobile.text,
          email: _email.text,
          lotId: _lotId!,
          rowVersion: _existing!.rowVersion,
        );
        final photoProblem = await _savePhoto(widget.id!, hadPhoto: _existing!.photoUrl != null);
        if (mounted) {
          showMessage(context, photoProblem ?? 'Saved.');
          context.pop(true);
        }
        return;
      }
      final created = await repos.createGuard(
        fullName: _name.text,
        mobile: _mobile.text,
        email: _email.text,
        lotId: _lotId!,
        password: _password.text,
      );
      final photoProblem = await _savePhoto(created.id, hadPhoto: false);
      if (!mounted) {
        return;
      }
      await showCredentials(context, title: 'Guard added', loginId: created.loginId, password: _password.text);
      if (mounted) {
        if (photoProblem != null) {
          showMessage(context, photoProblem);
        }
        context.pushReplacement('/guards/${created.id}');
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error);
        showSaveError(context, error, onReload: _load);
      }
    }
  }

  Future<String?> _savePhoto(int id, {required bool hadPhoto}) {
    final repos = ref.read(adminReposProvider);
    return savePhotoChoice(
      _photo,
      hadPhoto: hadPhoto,
      upload: (bytes) => repos.uploadGuardPhoto(id, bytes),
      remove: () => repos.removeGuardPhoto(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(allLotsProvider);
    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit guard')),
        body: _error == null ? const SkeletonList() : ErrorView(error: _error!, onRetry: _load),
      );
    }
    return FlowScaffold(
      title: _isEdit ? 'Edit guard' : 'Add guard',
      bottom: BusyButton(label: _isEdit ? 'Save' : 'Add guard', onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormPhoto(photoUrl: _existing?.photoUrl, choice: _photo, onChanged: (choice) => setState(() => _photo = choice)),
              FormSection(
                title: 'Details',
                children: accountFields(
                  name: _name,
                  mobile: _mobile,
                  email: _email,
                  error: _error,
                ),
              ),
              FormSection(
                title: 'Lot',
                children: [
                  AsyncBody(
                    value: lots,
                    onRetry: () => ref.invalidate(allLotsProvider),
                    loading: const LinearProgressIndicator(),
                    // Active lots, plus the guard's current lot if it was deactivated since (kept until changed).
                    data: (items) {
                      final options = items.where((l) => l.isActive || l.id == _existing?.lot?.id).toList();
                      return WhiteField(child: DropdownButtonFormField<int>(
                        initialValue: options.any((l) => l.id == _lotId) ? _lotId : null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Works at',
                          errorText: _error?.fieldError('lotId'),
                          helperText: 'Every Out and In this guard scans is recorded at this lot.',
                        ),
                        items: [
                          for (final lot in options)
                            DropdownMenuItem(value: lot.id, child: Text(lot.isActive ? lot.name : '${lot.name} (inactive)')),
                        ],
                        onChanged: (v) => setState(() => _lotId = v),
                        validator: (v) => v == null ? 'Pick the guard’s parking lot.' : null,
                      ));
                    },
                  ),
                ],
              ),
              if (!_isEdit)
                FormSection(
                  title: 'First password',
                  children: [
                    WhiteField(child: TextFormField(
                      controller: _password,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText: '8 to 128 characters. Shown once after saving.',
                        errorText: _error?.fieldError('password'),
                      ),
                      validator: passwordValidator,
                    )),
                  ],
                ),
              if (!_isEdit)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('The Guard ID is made automatically (prefix + year + number).', style: context.text.bodySmall),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Name, mobile, optional email (shared by the guard and admin forms).
List<Widget> accountFields({
  required TextEditingController name,
  required TextEditingController mobile,
  required TextEditingController email,
  required ApiException? error,
}) => [
  WhiteField(child: TextFormField(
    controller: name,
    textCapitalization: TextCapitalization.words,
    decoration: InputDecoration(labelText: 'Full name', errorText: error?.fieldError('fullName')),
    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the full name.' : null,
  )),
  WhiteField(child: TextFormField(
    controller: mobile,
    keyboardType: TextInputType.phone,
    decoration: InputDecoration(labelText: 'Mobile', hintText: '+9715…', errorText: error?.fieldError('mobile')),
    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a mobile number.' : null,
  )),
  WhiteField(child: TextFormField(
    controller: email,
    keyboardType: TextInputType.emailAddress,
    decoration: InputDecoration(labelText: 'Email (optional)', errorText: error?.fieldError('email')),
  )),
];
