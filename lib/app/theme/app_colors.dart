import 'package:material_ui/material_ui.dart';

/// Design tokens for the "Midnight Finance" theme.
///
/// Colors are exposed through a [ThemeExtension] so widgets never hardcode
/// palette values. Use `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.primary,
    required this.primaryHover,
    required this.income,
    required this.expense,
    required this.warning,
    required this.error,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.border,
    required this.divider,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color primary;
  final Color primaryHover;
  final Color income;
  final Color expense;
  final Color warning;
  final Color error;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color border;
  final Color divider;

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF101828),
    surface: Color(0xFF1B2A40),
    surfaceElevated: Color(0xFF22334D),
    primary: Color(0xFF478BFA),
    primaryHover: Color(0xFF6AA3FF),
    income: Color(0xFF35C995),
    expense: Color(0xFFFF987F),
    warning: Color(0xFFF5B85C),
    error: Color(0xFFF06464),
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: Color(0xFFAAB8CC),
    textDisabled: Color(0xFF65748B),
    border: Color(0xFF2B3B52),
    divider: Color(0xFF29384D),
  );

  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF3F7FC),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    primary: Color(0xFF2864DC),
    primaryHover: Color(0xFF1D50BB),
    income: Color(0xFF168B60),
    expense: Color(0xFFD45C56),
    warning: Color(0xFFA96A0B),
    error: Color(0xFFC83F48),
    textPrimary: Color(0xFF172B4D),
    textSecondary: Color(0xFF718096),
    textDisabled: Color(0xFFA0AEC0),
    border: Color(0xFFDFE7F1),
    divider: Color(0xFFE7EDF5),
  );

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? primary,
    Color? primaryHover,
    Color? income,
    Color? expense,
    Color? warning,
    Color? error,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    Color? border,
    Color? divider,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textDisabled: textDisabled ?? this.textDisabled,
      border: border ?? this.border,
      divider: divider ?? this.divider,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
