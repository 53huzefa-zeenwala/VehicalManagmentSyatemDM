import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Tab scaffold: Scan · Trips · Lots · Profile (D-072). The Scan tab is the camera, drawn up to the top edge.
class GuardShell extends StatelessWidget {
  const GuardShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    // Same widget for every tab (only `top` changes), so switching tabs never rebuilds the branches.
    body: SafeArea(top: shell.currentIndex != 0, bottom: false, child: shell),
    bottomNavigationBar: _TabBar(
      index: shell.currentIndex,
      onTab: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
    ),
  );
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.onTab});

  final int index;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    // Outline icon normally, filled when the tab is active (DESIGN_SYSTEM.md tab bar).
    Widget tab(int i, IconData icon, IconData activeIcon, String label) {
      final active = index == i;
      final color = active ? c.primary : c.text3;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: () => onTab(i),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(active ? activeIcon : icon, color: color, size: 24),
                const SizedBox(height: 3),
                Text(label, style: dmStyle(11, FontWeight.w600, color: color)),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.chrome,
        border: Border(top: BorderSide(color: c.border)),
        boxShadow: c.isDark ? null : const [BoxShadow(color: Color(0x140D1B1E), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              tab(0, Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded, 'Scan'),
              tab(1, Icons.route_outlined, Icons.route_rounded, 'Trips'),
              tab(2, Icons.local_parking_outlined, Icons.local_parking_rounded, 'Lots'),
              tab(3, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
