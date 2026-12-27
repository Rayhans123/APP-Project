import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

/// Screen width classes for phones, tablets, and laptops/PCs/web.
abstract final class AppBreakpoints {
  /// Phones are narrower than this.
  static const double tablet = 600;

  /// Tablets are narrower than this. Laptops, PCs, and desktop browsers are wider.
  static const double desktop = 1024;

  /// The side navigation rail replaces the bottom bar from this width up.
  static const double rail = 900;

  /// Card lists switch to multiple columns from this width up.
  static const double columns = 700;
}

extension AppResponsive on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isPhone => screenWidth < AppBreakpoints.tablet;

  bool get isTablet =>
      screenWidth >= AppBreakpoints.tablet &&
      screenWidth < AppBreakpoints.desktop;

  bool get isDesktop => screenWidth >= AppBreakpoints.desktop;

  /// Side navigation rail for tablets in landscape, laptops, PCs, and web.
  bool get useRail => screenWidth >= AppBreakpoints.rail;

  /// Horizontal page padding that grows a little on bigger screens.
  double get pagePadding {
    if (isDesktop) return AppSpacing.xxxl;
    if (isTablet) return AppSpacing.xxl;
    return AppSpacing.page;
  }

  /// Widest the page content may be. Desktop uses the full width so there
  /// are no empty side margins on laptops, PCs, and wide web windows.
  double get contentMaxWidth {
    if (isDesktop) return double.infinity;
    if (isTablet) return 760;
    return double.infinity;
  }

  /// Bottom sheets stay at a comfortable width on tablets and larger screens.
  BoxConstraints get sheetConstraints =>
      BoxConstraints(maxWidth: isPhone ? double.infinity : 640);
}

/// Lays [children] out in equal-width columns that adapt to the available
/// width. One column on phones, more on tablets and wide screens.
class AppResponsiveWrap extends StatelessWidget {
  const AppResponsiveWrap({
    super.key,
    required this.children,
    this.minItemWidth = 320,
    this.maxColumns = 3,
    this.spacing = AppSpacing.md,
  });

  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = (constraints.maxWidth / minItemWidth).floor();
        final columns = fit.clamp(1, maxColumns);
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}
