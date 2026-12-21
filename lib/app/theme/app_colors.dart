import 'package:material_ui/material_ui.dart';

/// Palet merek resmi Catat Laris sesuai identitas visual & PRD.
abstract final class AppBrandColors {
  static const Color darkBrown = Color(0xFF542A18);
  static const Color coffeeBrown = Color(0xFF87451F);
  static const Color caramel = Color(0xFFC77A36);
  static const Color warmCream = Color(0xFFFFF0D8);
  static const Color softBeige = Color(0xFFE8D3B5);

  // Extended Light Surfaces & Ink (kontras WCAG AA >= 4.5:1)
  static const Color lightBackground = Color(0xFFFBF7F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSubtle = Color(0xFFF6EFE6);
  static const Color lightTextPrimary = Color(0xFF2B160C);
  static const Color lightTextSecondary = Color(0xFF6B4E3D);
  static const Color lightBorder = Color(0xFFE4D2BC);

  // Extended Dark Surfaces & Ink (warm espresso dark mode, kontras >= 4.5:1)
  static const Color darkBackground = Color(0xFF1A120E);
  static const Color darkSurface = Color(0xFF241914);
  static const Color darkSurfaceElevated = Color(0xFF2F211A);
  static const Color darkAccent = Color(0xFFE0964E);
  static const Color darkTextPrimary = Color(0xFFFAF3EA);
  static const Color darkTextSecondary = Color(0xFFC9B5A4);
  static const Color darkBorder = Color(0xFF453126);

  // Semantic Status Colors (Light)
  static const Color successLight = Color(0xFF1F7A4C);
  static const Color successContainerLight = Color(0xFFE6F4EC);
  static const Color warningLight = Color(0xFFB5630A);
  static const Color warningContainerLight = Color(0xFFFEF3E2);
  static const Color dangerLight = Color(0xFFB9382C);
  static const Color dangerContainerLight = Color(0xFFFDECEB);
  static const Color infoLight = Color(0xFF255C8A);
  static const Color infoContainerLight = Color(0xFFE9F2FA);

  // Semantic Status Colors (Dark)
  static const Color successDark = Color(0xFF5CD692);
  static const Color successContainerDark = Color(0xFF173624);
  static const Color warningDark = Color(0xFFF6B55E);
  static const Color warningContainerDark = Color(0xFF3A2811);
  static const Color dangerDark = Color(0xFFFF867A);
  static const Color dangerContainerDark = Color(0xFF3D1B18);
  static const Color infoDark = Color(0xFF7CB8EB);
  static const Color infoContainerDark = Color(0xFF162B3D);
}

/// Token warna semantik berbasis ThemeExtension agar komponen tidak memakai hex mentah.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.danger,
    required this.dangerContainer,
    required this.info,
    required this.infoContainer,
    required this.surfaceSubtle,
    required this.border,
    required this.textSecondary,
    required this.brandWarmSurface,
  });

  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color danger;
  final Color dangerContainer;
  final Color info;
  final Color infoContainer;
  final Color surfaceSubtle;
  final Color border;
  final Color textSecondary;
  final Color brandWarmSurface;

  static const AppSemanticColors light = AppSemanticColors(
    success: AppBrandColors.successLight,
    successContainer: AppBrandColors.successContainerLight,
    warning: AppBrandColors.warningLight,
    warningContainer: AppBrandColors.warningContainerLight,
    danger: AppBrandColors.dangerLight,
    dangerContainer: AppBrandColors.dangerContainerLight,
    info: AppBrandColors.infoLight,
    infoContainer: AppBrandColors.infoContainerLight,
    surfaceSubtle: AppBrandColors.lightSurfaceSubtle,
    border: AppBrandColors.lightBorder,
    textSecondary: AppBrandColors.lightTextSecondary,
    brandWarmSurface: AppBrandColors.warmCream,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: AppBrandColors.successDark,
    successContainer: AppBrandColors.successContainerDark,
    warning: AppBrandColors.warningDark,
    warningContainer: AppBrandColors.warningContainerDark,
    danger: AppBrandColors.dangerDark,
    dangerContainer: AppBrandColors.dangerContainerDark,
    info: AppBrandColors.infoDark,
    infoContainer: AppBrandColors.infoContainerDark,
    surfaceSubtle: AppBrandColors.darkSurfaceElevated,
    border: AppBrandColors.darkBorder,
    textSecondary: AppBrandColors.darkTextSecondary,
    brandWarmSurface: Color(0xFF352319),
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? danger,
    Color? dangerContainer,
    Color? info,
    Color? infoContainer,
    Color? surfaceSubtle,
    Color? border,
    Color? textSecondary,
    Color? brandWarmSurface,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      danger: danger ?? this.danger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textSecondary: textSecondary ?? this.textSecondary,
      brandWarmSurface: brandWarmSurface ?? this.brandWarmSurface,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      brandWarmSurface:
          Color.lerp(brandWarmSurface, other.brandWarmSurface, t)!,
    );
  }
}

extension AppSemanticColorsX on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
