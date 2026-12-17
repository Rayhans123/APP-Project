import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    (icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
    (
      icon: Icons.swap_horiz_outlined,
      selectedIcon: Icons.swap_horiz,
      label: 'Transaksi',
    ),
    (
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
      label: 'Dompet',
    ),
    (
      icon: Icons.pie_chart_outline,
      selectedIcon: Icons.pie_chart,
      label: 'Laporan',
    ),
    (
      icon: Icons.calculate_outlined,
      selectedIcon: Icons.calculate,
      label: 'Kalkulator',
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

  /// Back on a secondary tab returns to Home first; back on Home leaves the
  /// app as usual.
  Widget _withBackToHome(int index, Widget child) {
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (index != 0) widget.navigationShell.goBranch(0);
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
      return _withBackToHome(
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
    return _withBackToHome(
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
