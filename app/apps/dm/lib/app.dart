import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin/router.dart' as admin;
import 'guard/router.dart' as guard;

/// DM: one app for staff (guards) and admins (D-088). Signed out, it shows sign-in with the Staff / Admin toggle;
/// signed in, the signed-in role's screens: an admin gets the admin router, everyone else the guard router.
class DmApp extends ConsumerWidget {
  const DmApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(sessionProvider.select((s) => s is SignedIn && s.me.role == UserRole.admin));
    return MaterialApp.router(
      title: 'DM',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(isAdmin ? admin.routerProvider : guard.routerProvider),
      // Pushes received while open, and tapped ones (D-061), handled by the signed-in side.
      builder: (_, child) => PushListener(
        onOpen: isAdmin ? admin.openPush : guard.openPush,
        onReceived: isAdmin ? admin.onPushReceived : guard.onPushReceived,
        child: child!,
      ),
    );
  }
}
