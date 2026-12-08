import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';

/// C-05: the admin's photo and details, status, app version, activity this month and all time, the trips they closed
/// and transfers they created (roadmap part 6), theme, change password, log out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Own photo through `auth/me/photo` (D-068), then everything that shows it reloads.
  Future<void> _savePhoto(BuildContext context, WidgetRef ref, Future<Me> Function(Repos repos) save) async {
    // Read before the await: this screen may be gone when the upload finishes.
    final repos = ref.read(reposProvider);
    final session = ref.read(sessionProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    final me = await save(repos);
    container
      ..invalidate(myProfileProvider)
      ..invalidate(adminAccountProvider(me.id))
      ..invalidate(adminsProvider);
    await session.refreshMe();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final themeMode = ref.watch(themeModeProvider);
    final profile = ref.watch(myProfileProvider);
    final c = context.dm;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myProfileProvider);
          await Future.wait([ref.read(sessionProvider.notifier).refreshMe(), ref.read(myProfileProvider.future).then((_) {}, onError: (_) {})]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 24),
          children: [
            ProfileHeader(
              name: me.fullName,
              subtitle: 'Admin · ${me.loginId}',
              photoUrl: me.photoUrl,
              upload: (bytes) => _savePhoto(context, ref, (repos) => repos.uploadMyPhoto(bytes)),
              remove: () => _savePhoto(context, ref, (repos) => repos.removeMyPhoto()),
            ),
            const SizedBox(height: DmSize.gap),
            AppCard(
              child: Column(
                children: [
                  KeyValueRow('Mobile', me.mobile),
                  if (me.email != null) KeyValueRow('Email', me.email!),
                ],
              ),
            ),
            switch (profile) {
              AsyncValue(:final value?) => ProfileSections(
                profile: value,
                own: true,
                onOpenTrip: (id) => context.push('/trips/$id'),
                onOpenTransfer: (id) => context.push('/transfers/$id'),
              ),
              AsyncValue(:final error?) => ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(myProfileProvider)),
              _ => const SkeletonList(count: 3, height: 70),
            },
            const SectionLabel('Theme'),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {themeMode},
              onSelectionChanged: (value) => ref.read(themeModeProvider.notifier).state = value.first,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => context.push('/profile/password'),
              icon: const Icon(Icons.lock_rounded),
              label: const Text('Change password'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: c.dText),
              onPressed: () async {
                if (await confirmAction(context, title: 'Log out?', message: 'You can sign in again any time.', confirmLabel: 'Log out', cancelLabel: 'Stay')) {
                  await ref.read(sessionProvider.notifier).logout();
                }
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
            ),
            const SizedBox(height: 12),
            Center(child: Text('DM Admin ${AppConfig.appVersion}', style: context.text.labelSmall)),
          ],
        ),
      ),
    );
  }
}
