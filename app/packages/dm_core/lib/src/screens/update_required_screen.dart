import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// C-12: this app version is no longer supported (D-058). Shown in place of every screen until a newer version is
/// installed: the server's message (which version is needed), "Check again" and "Sign out".
class UpdateRequiredScreen extends ConsumerStatefulWidget {
  const UpdateRequiredScreen({super.key});

  @override
  ConsumerState<UpdateRequiredScreen> createState() => _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends ConsumerState<UpdateRequiredScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(SessionController session) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(sessionProvider.notifier));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final session = ref.watch(sessionProvider);
    final isAdmin = ref.watch(appRoleProvider) == UserRole.admin;
    final app = isAdmin ? 'DM Admin' : 'DM Staff';
    final message = session is UpdateRequired ? session.message : 'This version of $app is no longer supported.';
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: c.hero),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(DmSize.gutter + 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                    child: Icon(Icons.system_update_rounded, size: 40, color: c.isDark ? c.pDeep : c.primary),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Update required',
                  textAlign: TextAlign.center,
                  style: dmStyle(26, FontWeight.w800, color: Colors.white, spacing: -.6),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  key: const Key('updateMessage'),
                  textAlign: TextAlign.center,
                  style: dmStyle(15, FontWeight.w500, color: Colors.white),
                ),
                const SizedBox(height: 10),
                Text(
                  isAdmin
                      ? 'Install the new version of $app, then open it again.'
                      : 'Ask your admin for the new version of $app, install it, then open it again.',
                  textAlign: TextAlign.center,
                  style: dmStyle(13.5, FontWeight.w500, color: Colors.white70),
                ),
                const Spacer(),
                Text(
                  'Installed: $app ${AppConfig.appVersion}',
                  textAlign: TextAlign.center,
                  style: dmStyle(12.5, FontWeight.w600, color: Colors.white70),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('checkAgain'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: c.pDeep),
                  onPressed: _busy ? null : () => _run((s) => s.recheck()),
                  child: _busy
                      ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.pDeep))
                      : const Text('Check again'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: _busy ? null : () => _run((s) => s.logout()),
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
