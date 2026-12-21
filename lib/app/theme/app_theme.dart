import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:material_ui/material_ui.dart';

/// Konfigurasi ThemeData Light & Dark berbasis identitas visual Catat Laris.
abstract final class AppTheme {
  static ThemeData get light {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppBrandColors.darkBrown,
      onPrimary: Colors.white,
      primaryContainer: AppBrandColors.warmCream,
      onPrimaryContainer: AppBrandColors.darkBrown,
      secondary: AppBrandColors.caramel,
      onSecondary: Colors.white,
      secondaryContainer: AppBrandColors.softBeige,
      onSecondaryContainer: AppBrandColors.darkBrown,
      tertiary: AppBrandColors.coffeeBrown,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFF3E2D0),
      onTertiaryContainer: AppBrandColors.darkBrown,
      error: AppBrandColors.dangerLight,
      onError: Colors.white,
      errorContainer: AppBrandColors.dangerContainerLight,
      onErrorContainer: Color(0xFF6B1810),
      surface: AppBrandColors.lightSurface,
      onSurface: AppBrandColors.lightTextPrimary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: AppBrandColors.lightBackground,
      surfaceContainer: AppBrandColors.lightSurfaceSubtle,
      surfaceContainerHigh: AppBrandColors.warmCream,
      surfaceContainerHighest: AppBrandColors.softBeige,
      onSurfaceVariant: AppBrandColors.lightTextSecondary,
      outline: AppBrandColors.lightBorder,
      outlineVariant: Color(0xFFEFE4D6),
      shadow: Color(0x14542A18),
      scrim: Color(0x802B160C),
      inverseSurface: AppBrandColors.darkBrown,
      onInverseSurface: AppBrandColors.warmCream,
      inversePrimary: AppBrandColors.caramel,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      semanticColors: AppSemanticColors.light,
      scaffoldBackgroundColor: AppBrandColors.lightBackground,
      primaryTextColor: AppBrandColors.lightTextPrimary,
      secondaryTextColor: AppBrandColors.lightTextSecondary,
    );
  }

  static ThemeData get dark {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppBrandColors.darkAccent,
      onPrimary: Color(0xFF281308),
      primaryContainer: AppBrandColors.darkBrown,
      onPrimaryContainer: AppBrandColors.warmCream,
      secondary: AppBrandColors.caramel,
      onSecondary: Color(0xFF241106),
      secondaryContainer: Color(0xFF472716),
      onSecondaryContainer: AppBrandColors.warmCream,
      tertiary: AppBrandColors.softBeige,
      onTertiary: AppBrandColors.darkBrown,
      tertiaryContainer: Color(0xFF3E291C),
      onTertiaryContainer: AppBrandColors.warmCream,
      error: AppBrandColors.dangerDark,
      onError: Color(0xFF3B0E0A),
      errorContainer: AppBrandColors.dangerContainerDark,
      onErrorContainer: Color(0xFFFFDAD6),
      surface: AppBrandColors.darkSurface,
      onSurface: AppBrandColors.darkTextPrimary,
      surfaceContainerLowest: Color(0xFF140D0A),
      surfaceContainerLow: AppBrandColors.darkBackground,
      surfaceContainer: AppBrandColors.darkSurface,
      surfaceContainerHigh: AppBrandColors.darkSurfaceElevated,
      surfaceContainerHighest: Color(0xFF3B2A21),
      onSurfaceVariant: AppBrandColors.darkTextSecondary,
      outline: AppBrandColors.darkBorder,
      outlineVariant: Color(0xFF36251C),
      shadow: Color(0x4D000000),
      scrim: Color(0xB3000000),
      inverseSurface: AppBrandColors.warmCream,
      onInverseSurface: AppBrandColors.darkBrown,
      inversePrimary: AppBrandColors.darkBrown,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      semanticColors: AppSemanticColors.dark,
      scaffoldBackgroundColor: AppBrandColors.darkBackground,
      primaryTextColor: AppBrandColors.darkTextPrimary,
      secondaryTextColor: AppBrandColors.darkTextSecondary,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required AppSemanticColors semanticColors,
    required Color scaffoldBackgroundColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    final textTheme = AppTypography.buildTextTheme(
      primaryColor: primaryTextColor,
      secondaryColor: secondaryTextColor,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      textTheme: textTheme,
      extensions: [semanticColors],
      dividerTheme: DividerThemeData(
        color: semanticColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
        shape: Border(
          bottom: BorderSide(color: semanticColors.border),
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: semanticColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          side: BorderSide(color: semanticColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: semanticColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: semanticColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: colorScheme.error, width: 1.8),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected
                ? colorScheme.onPrimaryContainer
                : semanticColors.textSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? colorScheme.primary
                : semanticColors.textSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.onSurface.withValues(alpha: 0.35);
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return semanticColors.surfaceSubtle;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return semanticColors.surfaceSubtle;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return semanticColors.border;
        }),
        trackOutlineWidth: const WidgetStatePropertyAll(1.5),
      ),
    );
  }
}
