import 'package:intl/intl.dart';

/// Utilitas format dan parsing nominal Rupiah berbasis integer (PRD §10.3).
abstract final class CurrencyFormatter {
  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _plainNumberFormat = NumberFormat.decimalPattern(
    'id_ID',
  );

  static const String hiddenPlaceholder = 'Rp ••••••';

  /// Memformat integer Rupiah menjadi teks standar, contoh: `Rp 15.000` atau `-Rp 5.000`.
  static String format(
    int amount, {
    bool hidden = false,
    bool showPlusSign = false,
  }) {
    if (hidden) return hiddenPlaceholder;
    if (amount < 0) {
      return '-${_idrFormat.format(amount.abs()).trim()}';
    }
    final formatted = _idrFormat.format(amount).trim();
    if (showPlusSign && amount > 0) {
      return '+$formatted';
    }
    return formatted;
  }

  /// Memformat angka tanpa prefix `Rp`, contoh: `15.000` (untuk field input).
  static String formatPlain(int amount) {
    return _plainNumberFormat.format(amount);
  }

  /// Format ringkas untuk label sumbu grafik (`Rp 1,5 jt`, `Rp 250 rb`).
  static String formatCompact(int amount, {bool hidden = false}) {
    if (hidden) return hiddenPlaceholder;
    final sign = amount < 0 ? '-' : '';
    final abs = amount.abs();
    if (abs >= 1000000000) {
      final v = (abs / 1000000000).toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp $v M';
    }
    if (abs >= 1000000) {
      final v = (abs / 1000000).toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp $v jt';
    }
    if (abs >= 1000) {
      final v = (abs / 1000).toStringAsFixed(abs % 1000 == 0 ? 0 : 1).replaceAll('.', ',');
      return '${sign}Rp $v rb';
    }
    return '${sign}Rp $abs';
  }

  /// Mem-parse string input pengguna (misal `Rp 25.000` atau `25000`) menjadi integer.
  /// Mengembalikan `null` jika input kosong atau tidak valid.
  static int? parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;
    return int.tryParse(digitsOnly);
  }
}
