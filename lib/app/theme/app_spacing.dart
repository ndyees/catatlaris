import 'package:material_ui/material_ui.dart';

/// Skala spacing 4/8dp, border radius, dan breakpoint adaptif Catat Laris.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  // Border Radius
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;

  // Touch target minimum (UX Pro Max >= 44pt iOS / 48dp Android)
  static const double minTouchTarget = 48;

  // Responsive Breakpoints
  static const double mobileBreakpoint = 600;
  static const double desktopBreakpoint = 1024;
  static const double maxReadableContentWidth = 1280;

  static bool isMobile(double width) => width < mobileBreakpoint;
  static bool isTablet(double width) =>
      width >= mobileBreakpoint && width < desktopBreakpoint;
  static bool isDesktop(double width) => width >= desktopBreakpoint;

  static EdgeInsets pagePadding(double width) {
    if (isDesktop(width)) {
      return const EdgeInsets.symmetric(horizontal: lg, vertical: lg);
    }
    if (isTablet(width)) {
      return const EdgeInsets.symmetric(horizontal: md, vertical: md);
    }
    return const EdgeInsets.symmetric(horizontal: md, vertical: sm);
  }
}
