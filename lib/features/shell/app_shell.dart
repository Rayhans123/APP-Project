import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../core/localization.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  static List<({IconData icon, IconData selectedIcon, String label})> get _tabs => [
    (icon: Icons.home_outlined, selectedIcon: Icons.home, label: tr('Home')),
    (
      icon: Icons.swap_horiz_outlined,
      selectedIcon: Icons.swap_horiz,
      label: tr('Transaksi'),
    ),
    (
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
      label: tr('Dompet'),
    ),
    (
      icon: Icons.pie_chart_outline,
      selectedIcon: Icons.pie_chart,
      label: tr('Laporan'),
    ),
    (
      icon: Icons.calculate_outlined,
      selectedIcon: Icons.calculate,
      label: tr('Kalkulator'),
    ),
  ];

  late final AnimationController _transitionController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );

  late Animation<Offset> _slide = AlwaysStoppedAnimation(Offset.zero);
  late Animation<double> _fade = AlwaysStoppedAnimation(1);

  int? _previousIndex;
  final List<int> _branchHistory = [];
  bool _navigatingBack = false;

  @override
  void initState() {
    super.initState();
    _previousIndex = widget.navigationShell.currentIndex;
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = widget.navigationShell.currentIndex;
    if (_previousIndex != null && _previousIndex != index) {
      if (_navigatingBack) {
        _navigatingBack = false;
      } else {
        _branchHistory.add(_previousIndex!);
      }
      if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
        _transitionController.value = 1;
        _previousIndex = index;
        return;
      }
      final forward = index > _previousIndex!;
      final curved = CurvedAnimation(
        parent: _transitionController,
        curve: Curves.easeOutCubic,
      );
      _slide = Tween<Offset>(
        begin: Offset(forward ? 0.06 : -0.06, 0),
        end: Offset.zero,
      ).animate(curved);
      _fade = curved;
      _transitionController.forward(from: 0);
    }
    _previousIndex = index;
  }

  @override
  void dispose() {
    _transitionController.dispose();
    super.dispose();
  }

  void _onSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  /// Back returns to the previously visited tab or page. Only when there is
  /// no history left on Home does the system back leave the app.
  void _handleBack() {
    final shell = widget.navigationShell;
    while (_branchHistory.isNotEmpty) {
      final target = _branchHistory.removeLast();
      if (target != shell.currentIndex) {
        _navigatingBack = true;
        shell.goBranch(target);
        return;
      }
    }
    if (shell.currentIndex != 0) {
      _navigatingBack = true;
      shell.goBranch(0);
    }
  }

  Widget _withPreviousPageBack(int index, Widget child) {
    return PopScope(
      canPop: index == 0 && _branchHistory.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final index = navigationShell.currentIndex;
    // Keeps the layout readable on wide screens: the content stays centered
    // and never stretches across the whole window.
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.contentMaxWidth),
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(position: _slide, child: navigationShell),
        ),
      ),
    );

    // Phones and small tablets: bottom navigation bar.
    if (!context.useRail) {
      return _withPreviousPageBack(
        index,
        Scaffold(
          body: content,
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: _onSelected,
            destinations: [
              for (final tab in _tabs)
                NavigationDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.selectedIcon),
                  label: tab.label,
                ),
            ],
          ),
        ),
      );
    }

    // Tablets in landscape, laptops, PCs, and web: side navigation rail.
    return _withPreviousPageBack(
      index,
      Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        selectedIndex: index,
                        onDestinationSelected: _onSelected,
                        labelType: context.isDesktop
                            ? NavigationRailLabelType.all
                            : NavigationRailLabelType.selected,
                        destinations: [
                          for (final tab in _tabs)
                            NavigationRailDestination(
                              icon: Icon(tab.icon),
                              selectedIcon: Icon(tab.selectedIcon),
                              label: Text(tab.label),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }
}
