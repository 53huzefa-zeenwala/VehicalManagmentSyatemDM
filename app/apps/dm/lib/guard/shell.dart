import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Tab scaffold (D-076): Home · Trips · Scan (raised centre) · My lot · Profile, each under a navy title bar (D-089).
/// The Scan tab is the camera, drawn up to the top edge. Android back goes to Home, then asks before closing the app.
class GuardShell extends StatelessWidget {
  const GuardShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Branch index of the Scan tab (router.dart).
  static const scanTab = 2;

  static const _titles = ['DM', 'My trips', 'Scan', 'Your lot', 'Profile'];

  @override
  Widget build(BuildContext context) => ConfirmExit(
    appName: 'DM',
    onFirstTab: shell.currentIndex == 0,
    goToFirstTab: () => shell.goBranch(0),
    child: Scaffold(
      appBar: shell.currentIndex == scanTab ? null : AppBar(title: Text(_titles[shell.currentIndex])),
      // Same widget for every tab, so switching tabs never rebuilds the branches.
      body: shell,
      bottomNavigationBar: _TabBar(
        index: shell.currentIndex,
        onTab: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
      ),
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

    // Scan: a raised round button in the centre, the guard's main action.
    Widget scan() {
      final active = index == GuardShell.scanTab;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: 'Scan',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTab(GuardShell.scanTab),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  // Yellow, the main action (D-089).
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                    border: active ? Border.all(color: c.pDeep, width: 3) : null,
                    boxShadow: [BoxShadow(color: c.accent.withValues(alpha: .45), blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: Icon(Icons.qr_code_scanner_rounded, color: c.onAccent, size: 26),
                ),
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
              tab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
              tab(1, Icons.route_outlined, Icons.route_rounded, 'Trips'),
              scan(),
              tab(3, Icons.local_parking_outlined, Icons.local_parking_rounded, 'My lot'),
              tab(4, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
