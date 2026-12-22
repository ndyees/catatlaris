/// Definisi konstanta rute GoRouter untuk seluruh modul Catat Laris.
abstract final class AppRoutes {
  // 5 Menu Utama (PRD §4)
  static const String dashboard = '/dashboard';
  static const String pos = '/pos';
  static const String finance = '/finance';
  static const String profitCalculator = '/profit-calculator';
  static const String feedback = '/feedback';

  // Modul Pendukung
  static const String products = '/products';
  static const String categories = '/categories';
  static const String transactions = '/transactions';
  static const String expenses = '/expenses';
  static const String inventory = '/inventory';
  static const String backup = '/backup';
  static const String settings = '/settings';

  // Keamanan PIN & Onboarding
  static const String lock = '/lock';
  static const String storeSetup = '/setup-store';
}
