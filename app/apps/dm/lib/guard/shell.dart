import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Tab scaffold (D-090, after the client's mockup): a white bar with three icons, Home · Profile · Settings. Each
/// screen draws its own title bar; Scan, Vehicles out, Your lot and Today open from the Home tiles, under this bar.
/// Android back goes back to Home, then asks before closing the app.
class GuardShell extends StatelessWidget {
  const GuardShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => ConfirmExit(
    appName: 'DM',
    onFirstTab: shell.currentIndex == 0,
    goToFirstTab: () => shell.goBranch(0),
    child: Scaffold(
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
    // White with navy icons in both themes, as in the mockup; the active tab sits on a yellow pill.
    const c = DmColors.light;
    Widget tab(int i, IconData icon, IconData activeIcon, String label) {
      final active = index == i;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: () => onTab(i),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                decoration: BoxDecoration(
                  color: active ? c.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(active ? activeIcon : icon, color: c.text, size: 30),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x1F0D1B1E), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              tab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
              tab(1, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
              tab(2, Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
            ],
          ),
        ),
      ),
    );
  }
}
