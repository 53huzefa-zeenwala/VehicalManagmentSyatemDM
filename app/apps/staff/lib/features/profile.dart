import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// S-24: photo (set or removed by the driver, D-068), details, driving licence, status, app version, activity this month and all time, latest trips and
/// transfers (roadmap part 6), theme, change password, log out. No assigned lots: staff aren't tied to lots (D-047).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Own photo through `auth/me/photo` (D-068); the session's copy of the account then shows it everywhere.
  Future<void> _savePhoto(WidgetRef ref, Future<Me> Function(Repos repos) save) async {
    // Read before the await: this screen may be gone when the upload finishes.
    final repos = ref.read(reposProvider);
    final session = ref.read(sessionProvider.notifier);
    await save(repos);
    await session.refreshMe();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final themeMode = ref.watch(themeModeProvider);
    final profile = ref.watch(myProfileProvider);
    final c = context.dm;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myProfileProvider);
        await Future.wait([ref.read(sessionProvider.notifier).refreshMe(), ref.read(myProfileProvider.future).then((_) {}, onError: (_) {})]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, 12, DmSize.gutter, 24),
        children: [
          ProfileHeader(
            name: me.fullName,
            subtitle: 'Staff · driver · ${me.loginId}',
            photoUrl: me.photoUrl,
            upload: (bytes) => _savePhoto(ref, (repos) => repos.uploadMyPhoto(bytes)),
            remove: () => _savePhoto(ref, (repos) => repos.removeMyPhoto()),
          ),
          const SizedBox(height: DmSize.gap),
          AppCard(
            child: Column(
              children: [
                KeyValueRow('Mobile', me.mobile),
                if (me.email != null) KeyValueRow('Email', me.email!),
                KeyValueRow('Driving licence', me.licenceNumber ?? '—'),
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
              final sure = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Log out?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Stay')),
                    TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Log out')),
                  ],
                ),
              );
              if (sure ?? false) {
                await ref.read(sessionProvider.notifier).logout();
              }
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log out'),
          ),
          const SizedBox(height: 12),
          Center(child: Text('DM Staff ${AppConfig.appVersion}', style: context.text.labelSmall)),
        ],
      ),
    );
  }
}
