import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../models/models.dart';
import '../net/api_exception.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/widgets.dart';

/// C-02 (D-088, D-089): navy screen with the DM mark, a Staff / Admin toggle, then ID and password. Errors come from
/// the API (wrong ID or password, locked, deactivated, connection) or from signing in on the wrong side.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _loginId = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _loginId.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(_loginId.text, _password.text);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.detail);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Navy in both themes, so it is always drawn with the dark theme (D-090).
  @override
  Widget build(BuildContext context) => Theme(data: AppTheme.darkTheme, child: Builder(builder: _buildScreen));

  Widget _buildScreen(BuildContext context) {
    const c = DmColors.dark;
    final isAdmin = ref.watch(appRoleProvider) == UserRole.admin;
    final idLabel = isAdmin ? 'Admin ID' : 'Staff ID';
    final session = ref.watch(sessionProvider);
    final notice = _error ?? (session is SignedOut ? session.message : null);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.pDeep,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(DmSize.gutter + 4, 24, DmSize.gutter + 4, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _form,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 72,
                            height: 72,
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                            // The owner's logo for the chosen side (D-080, D-081).
                            child: Image.asset(
                              'packages/dm_core/assets/brand/logo-${isAdmin ? 'admin' : 'guard'}.png',
                              semanticLabel: 'DM',
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'DM',
                          textAlign: TextAlign.center,
                          style: dmStyle(52, FontWeight.w800, color: Colors.white, spacing: -1.5, height: 1),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Fleet & Parking',
                          textAlign: TextAlign.center,
                          style: dmStyle(22, FontWeight.w800, color: Colors.white, spacing: -.4),
                        ),
                        const SizedBox(height: 28),
                        _RoleToggle(
                          role: ref.watch(appRoleProvider),
                          onChanged: _busy
                              ? null
                              : (role) {
                                  ref.read(appRoleProvider.notifier).state = role;
                                  setState(() => _error = null);
                                },
                        ),
                        const SizedBox(height: 22),
                        if (notice != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: c.dSoft, borderRadius: BorderRadius.circular(14)),
                            child: Row(
                              children: [
                                Icon(Icons.error_rounded, color: c.dText, size: 20),
                                const SizedBox(width: 8),
                                Expanded(child: Text(notice, style: dmStyle(13.5, FontWeight.w600, color: c.dText))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _FieldLabel(idLabel),
                        WhiteField(child: TextFormField(
                          key: const Key('loginId'),
                          controller: _loginId,
                          textAlignVertical: TextAlignVertical.center,
                          textCapitalization: TextCapitalization.characters,
                          autofillHints: const [AutofillHints.username],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(hintText: idLabel, prefixIcon: const Icon(Icons.badge_rounded)),
                          validator: (value) => (value ?? '').trim().isEmpty ? 'Enter your $idLabel.' : null,
                        )),
                        const SizedBox(height: 14),
                        const _FieldLabel('Password'),
                        WhiteField(child: TextFormField(
                          key: const Key('password'),
                          controller: _password,
                          textAlignVertical: TextAlignVertical.center,
                          obscureText: _hidePassword,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            hintText: 'Password',
                            prefixIcon: const Icon(Icons.lock_rounded),
                            suffixIcon: IconButton(
                              tooltip: _hidePassword ? 'Show password' : 'Hide password',
                              icon: Icon(_hidePassword ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                              onPressed: () => setState(() => _hidePassword = !_hidePassword),
                            ),
                          ),
                          validator: (value) => (value ?? '').isEmpty ? 'Enter your password.' : null,
                        )),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            style: TextButton.styleFrom(foregroundColor: Colors.white),
                            onPressed: () => _forgotPassword(context, isAdmin: isAdmin),
                            child: const Text('Forgot password?'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          key: const Key('signIn'),
                          style: FilledButton.styleFrom(
                            disabledBackgroundColor: c.accent.withValues(alpha: .6),
                            disabledForegroundColor: c.onAccent,
                          ),
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onAccent),
                                )
                              : const Text('Sign in'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _forgotPassword(BuildContext context, {required bool isAdmin}) => showModalBottomSheet<void>(
    context: context,
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(DmSize.gutter, 0, DmSize.gutter, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Forgot your password?', style: context.text.titleLarge),
          const SizedBox(height: 8),
          Text(
            isAdmin
                ? 'Ask another admin to reset it in Manage → Admins. You can change it in your profile after signing in.'
                : 'Ask your admin to reset it. They give you a new password, and you can change it in Settings after '
                      'signing in.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
        ],
      ),
    ),
  );
}

/// Staff | Admin, the selected side in yellow (client mockup, D-088).
class _RoleToggle extends StatelessWidget {
  const _RoleToggle({required this.role, required this.onChanged});

  final UserRole role;
  final ValueChanged<UserRole>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    Widget side(UserRole value, String label) {
      final selected = role == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            key: Key('role-${value.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null || selected ? null : () => onChanged!(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? c.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(label, style: dmStyle(15, FontWeight.w700, color: c.onAccent)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [side(UserRole.guard, 'Staff'), side(UserRole.admin, 'Admin')]),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 6),
    child: Text(text, style: dmStyle(13.5, FontWeight.w600, color: Colors.white)),
  );
}
