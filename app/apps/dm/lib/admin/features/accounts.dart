import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import '../widgets/admin_widgets.dart';
import 'guards.dart';

/// A-17: admin accounts. Tap one for its detail; add, edit, reset password, activate or deactivate (never yourself,
/// AUTH-06).
class AdminsScreen extends ConsumerWidget {
  const AdminsScreen({super.key});

  Future<void> _toggle(BuildContext context, WidgetRef ref, AdminAccount a) async {
    final sure = await confirmAction(
      context,
      title: a.isActive ? 'Deactivate ${a.fullName}?' : 'Activate ${a.fullName}?',
      message: a.isActive ? 'They are signed out at once and can’t sign in.' : 'They can sign in to DM again.',
      confirmLabel: a.isActive ? 'Deactivate' : 'Activate',
      danger: a.isActive,
    );
    if (!sure) {
      return;
    }
    try {
      await ref.read(adminReposProvider).setAdminActive(a.id, isActive: !a.isActive, rowVersion: a.rowVersion);
      ref.invalidate(adminsProvider);
    } on ApiException catch (error) {
      if (context.mounted) {
        showSaveError(context, error, onReload: () => ref.invalidate(adminsProvider));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admins = ref.watch(adminsProvider);
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Admins')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/admins/new');
          ref.invalidate(adminsProvider);
        },
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add admin'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminsProvider);
          await ref.read(adminsProvider.future);
        },
        child: AsyncBody(
          value: admins,
          onRetry: () => ref.invalidate(adminsProvider),
          data: (items) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 96),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final a = items[i];
              final isMe = a.id == me.id;
              return AppCard(
                onTap: () async {
                  await context.push('/admins/${a.id}');
                  ref.invalidate(adminsProvider);
                },
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                child: Builder(builder: (context) => Row(
                  children: [
                    Avatar(name: a.fullName, photoUrl: a.photoUrl, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isMe ? '${a.fullName} (you)' : a.fullName, style: context.text.titleSmall),
                          Text('${a.loginId} · ${a.mobile}', style: context.text.bodySmall),
                        ],
                      ),
                    ),
                    if (!a.isActive) activeBadge(false),
                    PopupMenuButton<int>(
                      tooltip: 'More',
                      onSelected: (value) async {
                        switch (value) {
                          case 0:
                            await context.push('/admins/${a.id}/edit');
                            ref.invalidate(adminsProvider);
                          case 1:
                            await showResetPassword(
                              context,
                              name: a.fullName,
                              reset: (password) => ref.read(adminReposProvider).resetAdminPassword(a.id, password),
                            );
                            // The reset updates the account (new rowVersion): reload before any further edit.
                            ref.invalidate(adminsProvider);
                          case 2:
                            await _toggle(context, ref, a);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 0, child: Text('Edit')),
                        if (!isMe) const PopupMenuItem(value: 1, child: Text('Reset password')),
                        if (!isMe) PopupMenuItem(value: 2, child: Text(a.isActive ? 'Deactivate' : 'Activate')),
                      ],
                    ),
                  ],
                )),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A-17 detail (roadmap part 6): photo, details, status, last seen, app version, sign-in state, activity this month
/// and all time, the trips they ended; edit, reset password, (de)activate (not yourself).
class AdminDetailScreen extends ConsumerStatefulWidget {
  const AdminDetailScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<AdminDetailScreen> createState() => _AdminDetailScreenState();
}

class _AdminDetailScreenState extends ConsumerState<AdminDetailScreen> {
  int get id => widget.id;

  /// Safe after an await: does nothing once the screen is gone.
  void _reload() {
    if (!mounted) {
      return;
    }
    ref.invalidate(adminAccountProvider(id));
    ref.invalidate(adminProfileProvider(id));
    ref.invalidate(adminsProvider);
  }

  Future<void> _toggleActive(AdminAccount a) async {
    final sure = await confirmAction(
      context,
      title: a.isActive ? 'Deactivate ${a.fullName}?' : 'Activate ${a.fullName}?',
      message: a.isActive ? 'They are signed out at once and can’t sign in.' : 'They can sign in to DM again.',
      confirmLabel: a.isActive ? 'Deactivate' : 'Activate',
      danger: a.isActive,
    );
    if (!sure) {
      return;
    }
    try {
      await ref.read(adminReposProvider).setAdminActive(id, isActive: !a.isActive, rowVersion: a.rowVersion);
      if (!mounted) {
        return;
      }
      _reload();
      showMessage(context, a.isActive ? 'Deactivated.' : 'Activated.');
    } on ApiException catch (error) {
      if (mounted) {
        showSaveError(context, error, onReload: _reload);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAccountProvider(id));
    final profile = ref.watch(adminProfileProvider(id));
    final me = ref.watch(meProvider);
    final isMe = me.id == id;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin'),
        actions: [
          if (admin.hasValue)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () async {
                await context.push('/admins/$id/edit');
                _reload();
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await Future.wait([ref.read(adminAccountProvider(id).future), ref.read(adminProfileProvider(id).future).then((_) {}, onError: (_) {})]);
        },
        child: AsyncBody(
          value: admin,
          onRetry: _reload,
          data: (a) => ListView(
            padding: const EdgeInsets.fromLTRB(DmSize.gutter, DmSize.pageTop, DmSize.gutter, 24),
            children: [
              Row(
                children: [
                  PhotoEditor(
                    photoUrl: a.photoUrl,
                    size: 96,
                    placeholder: Avatar(name: a.fullName, size: 60),
                    upload: (bytes) async {
                      final session = ref.read(sessionProvider.notifier);
                      await ref.read(adminReposProvider).uploadAdminPhoto(id, bytes);
                      if (isMe) {
                        await session.refreshMe();
                      }
                      _reload();
                    },
                    remove: () async {
                      final session = ref.read(sessionProvider.notifier);
                      await ref.read(adminReposProvider).removeAdminPhoto(id);
                      if (isMe) {
                        await session.refreshMe();
                      }
                      _reload();
                    },
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isMe ? '${a.fullName} (you)' : a.fullName, style: context.text.titleLarge),
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: () => copyText(context, a.loginId, what: 'Admin ID copied'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(a.loginId, style: dmStyle(15, FontWeight.w700, color: context.dm.primary, tabular: true)),
                              const SizedBox(width: 4),
                              Icon(Icons.copy_rounded, size: 16, color: context.dm.primary),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        activeBadge(a.isActive),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  children: [
                    KeyValueRow('Mobile', a.mobile),
                    if (a.email != null) KeyValueRow('Email', a.email!),
                  ],
                ),
              ),
              if (!isMe) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => showResetPassword(
                          context,
                          name: a.fullName,
                          reset: (password) async {
                            await ref.read(adminReposProvider).resetAdminPassword(id, password);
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
                        style: a.isActive ? OutlinedButton.styleFrom(foregroundColor: DmColors.light.dText) : null,
                        onPressed: () => _toggleActive(a),
                        icon: Icon(a.isActive ? Icons.block_rounded : Icons.check_circle_rounded),
                        label: Text(a.isActive ? 'Deactivate' : 'Activate'),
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
                      name: a.fullName,
                      message: 'They are signed out at once and can’t sign in again. The audit log still shows their name.',
                      delete: () => ref.read(adminReposProvider).deleteAdmin(id),
                    );
                    if (deleted && context.mounted) {
                      ref.invalidate(adminsProvider);
                      context.pop();
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete admin'),
                ),
              ],
              switch (profile) {
                AsyncValue(:final value?) => ProfileSections(
                  profile: value,
                  own: isMe,
                  showActive: false, // the header shows it
                  onOpenTrip: (tripId) => context.push('/trips/$tripId'),
                ),
                AsyncValue(:final error?) => ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(adminProfileProvider(id))),
                _ => const SkeletonList(count: 2, height: 70),
              },
            ],
          ),
        ),
      ),
    );
  }
}

/// A-17 form: photo (D-068), name, mobile, email; on create also the first password. The Admin ID (ADM + YY + 5 digits) is made
/// by the server (D-037).
class AdminFormScreen extends ConsumerStatefulWidget {
  const AdminFormScreen({super.key, this.id});

  final int? id;

  @override
  ConsumerState<AdminFormScreen> createState() => _AdminFormScreenState();
}

class _AdminFormScreenState extends ConsumerState<AdminFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  AdminAccount? _existing;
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
      final a = await ref.read(adminReposProvider).admin(widget.id!);
      if (!mounted) {
        return;
      }
      setState(() {
        _existing = a;
        _name.text = a.fullName;
        _mobile.text = a.mobile;
        _email.text = a.email ?? '';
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
        await repos.updateAdmin(
          widget.id!,
          fullName: _name.text,
          mobile: _mobile.text,
          email: _email.text,
          rowVersion: _existing!.rowVersion,
        );
        final photoProblem = await _savePhoto(widget.id!, hadPhoto: _existing!.photoUrl != null);
        if (widget.id == ref.read(meProvider).id) {
          await ref.read(sessionProvider.notifier).refreshMe();
        }
        if (mounted) {
          showMessage(context, photoProblem ?? 'Saved.');
          context.pop(true);
        }
        return;
      }
      final created = await repos.createAdmin(
        fullName: _name.text,
        mobile: _mobile.text,
        email: _email.text,
        password: _password.text,
      );
      final photoProblem = await _savePhoto(created.id, hadPhoto: false);
      if (mounted) {
        await showCredentials(context, title: 'Admin added', loginId: created.loginId, password: _password.text);
      }
      if (mounted) {
        if (photoProblem != null) {
          showMessage(context, photoProblem);
        }
        context.pop(true);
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
      upload: (bytes) => repos.uploadAdminPhoto(id, bytes),
      remove: () => repos.removeAdminPhoto(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit admin')),
        body: _error == null ? const SkeletonList() : ErrorView(error: _error!, onRetry: _load),
      );
    }
    return FlowScaffold(
      title: _isEdit ? 'Edit admin' : 'Add admin',
      bottom: BusyButton(label: _isEdit ? 'Save' : 'Add admin', onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormPhoto(photoUrl: _existing?.photoUrl, choice: _photo, onChanged: (choice) => setState(() => _photo = choice)),
              FormSection(title: 'Details', children: accountFields(name: _name, mobile: _mobile, email: _email, error: _error)),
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
            ],
          ),
        ),
      ],
    );
  }
}
