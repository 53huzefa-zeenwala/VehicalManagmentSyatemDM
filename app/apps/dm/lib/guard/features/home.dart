import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state.dart';
import 'scan.dart';

/// G-00 Home, "Action" (D-076, D-090): only the big action tiles, as in the client's mockup. After a Start or End the
/// guard lands here, with the action confirmed above the tiles.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasLot = ref.watch(meProvider.select((me) => me.lot != null));
    final last = ref.watch(lastActionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Action')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DmSize.gutter, 24, DmSize.gutter, 24),
        children: [
          if (last != null) ...[_LastActionBanner(action: last), const SizedBox(height: 16)],
          if (!hasLot) ...[const AppCard(child: NoLotView()), const SizedBox(height: 16)],
          _ActionTiles(hasLot: hasLot),
        ],
      ),
    );
  }
}

/// Two by two square tiles, text only (D-090): Scan vehicle in yellow (the main action, Out or In), then the vehicles
/// still out, the guard's lot and today's Outs and Ins. With no lot there is nothing to scan, so that tile is left out.
class _ActionTiles extends StatelessWidget {
  const _ActionTiles({required this.hasLot});

  final bool hasLot;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      if (hasLot) _Tile('Scan vehicle', () => context.go('/home/scan'), main: true),
      _Tile('Vehicles out', () => context.go('/home/out')),
      _Tile('Your lot', () => context.go('/home/lot')),
      _Tile('Today', () => context.go('/home/today')),
    ];
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 18,
      crossAxisSpacing: 18,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: tiles,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.onTap, {this.main = false});

  final String label;
  final VoidCallback onTap;
  final bool main;

  @override
  Widget build(BuildContext context) {
    const c = DmColors.light;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: main ? c.accent : c.surface,
        borderRadius: BorderRadius.circular(DmSize.rTile),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: dmStyle(24, FontWeight.w800, color: c.onAccent, height: 1.15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirms the last Start or End (and any lot warning from it).
class _LastActionBanner extends StatelessWidget {
  const _LastActionBanner({required this.action});

  final LastAction action;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final warning = action.warnings.firstOrNull;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: warning == null ? c.pSoft : c.wSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              warning == null ? Icons.check_circle_rounded : Icons.warning_rounded,
              size: 20,
              color: warning == null ? c.onPSoft : c.warn,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(action.text, style: dmStyle(14, FontWeight.w700, color: c.text)),
                  if (warning != null) Text(warning.message, style: dmStyle(12.5, FontWeight.w500, color: c.text2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
