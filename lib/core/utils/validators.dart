import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';

/// Kumpulan validator input yang konsisten untuk form & domain logic.
abstract final class AppValidators {
  static String? requiredText(String? value, {required String fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? requiredAmount(
    String? value, {
    required String fieldName,
    bool allowZero = false,
  }) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = CurrencyFormatter.parse(value);
    if (parsed == null) {
      return '$fieldName harus berupa angka yang valid';
    }
    if (allowZero ? parsed < 0 : parsed <= 0) {
      return allowZero
          ? '$fieldName tidak boleh bernilai negatif'
          : '$fieldName harus lebih besar dari Rp 0';
    }
    return null;
  }

  /// Validator harga modal opsional (PRD §4.3.1: boleh kosong/NULL, jika diisi wajib >= 0).
  static String? optionalCostAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = CurrencyFormatter.parse(value);
    if (parsed == null || parsed < 0) {
      return 'Harga modal harus berupa angka >= 0 atau dikosongkan';
    }
    return null;
  }

  static String? positiveInteger(String? value, {required String fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      return '$fieldName harus berupa angka bulat positif';
    }
    return null;
  }

  static String? nonNegativeInteger(
    String? value, {
    required String fieldName,
  }) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 0) {
      return '$fieldName harus berupa angka bulat >= 0';
    }
    return null;
  }

  static String? pin(String? value) {
    if (value == null || value.isEmpty) {
      return 'PIN wajib diisi';
    }
    if (!RegExp(r'^\d+$').hasMatch(value)) {
      return 'PIN hanya boleh berisi angka';
    }
    if (value.length != AppConstants.pinLength) {
      return 'PIN harus terdiri dari ${AppConstants.pinLength} digit';
    }
    return null;
  }
}
