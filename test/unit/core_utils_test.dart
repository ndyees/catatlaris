import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/errors/failure.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('CurrencyFormatter', () {
    test('formats positive, zero, negative, and hidden Rupiah integers', () {
      expect(CurrencyFormatter.format(0), 'Rp 0');
      expect(CurrencyFormatter.format(15000), 'Rp 15.000');
      expect(CurrencyFormatter.format(-7500), '-Rp 7.500');
      expect(CurrencyFormatter.format(15000, showPlusSign: true), '+Rp 15.000');
      expect(
        CurrencyFormatter.format(150000, hidden: true),
        CurrencyFormatter.hiddenPlaceholder,
      );
    });

    test('formats compact Rupiah values cleanly', () {
      expect(CurrencyFormatter.formatCompact(1500000), 'Rp 1,5 jt');
      expect(CurrencyFormatter.formatCompact(250000), 'Rp 250 rb');
      expect(CurrencyFormatter.formatCompact(500), 'Rp 500');
    });

    test('parses formatted strings back to integer Rupiah', () {
      expect(CurrencyFormatter.parse('Rp 25.000'), 25000);
      expect(CurrencyFormatter.parse('120000'), 120000);
      expect(CurrencyFormatter.parse(''), isNull);
      expect(CurrencyFormatter.parse('abc'), isNull);
    });
  });

  group('AppValidators', () {
    test('allows empty optional cost price (PRD §4.3.1)', () {
      expect(AppValidators.optionalCostAmount(null), isNull);
      expect(AppValidators.optionalCostAmount(''), isNull);
      expect(AppValidators.optionalCostAmount('   '), isNull);
      expect(AppValidators.optionalCostAmount('0'), isNull);
      expect(AppValidators.optionalCostAmount('12.500'), isNull);
    });

    test('validates required selling price and PIN format', () {
      expect(
        AppValidators.requiredAmount('', fieldName: 'Harga jual'),
        isNotNull,
      );
      expect(
        AppValidators.requiredAmount('0', fieldName: 'Harga jual'),
        isNotNull,
      );
      expect(
        AppValidators.requiredAmount(
          '0',
          fieldName: 'Diskon',
          allowZero: true,
        ),
        isNull,
      );
      expect(AppValidators.pin('123456'), isNull);
      expect(AppValidators.pin('12345'), isNotNull);
      expect(AppValidators.pin('12ab56'), isNotNull);
    });
  });

  group('IdGenerator & DateFormatter', () {
    test('generates unique UUIDs and formatted document numbers', () {
      final id1 = IdGenerator.newId();
      final id2 = IdGenerator.newId();
      expect(id1, isNot(equals(id2)));

      final sampleDate = DateTime(2026, 12, 21, 9, 30);
      expect(
        IdGenerator.buildInvoiceNumber(sampleDate, 7),
        'CL-20261221-0007',
      );
      expect(
        IdGenerator.buildRefundNumber(sampleDate, 12),
        'RF-20261221-0012',
      );
    });

    test('computes local day/week/month boundaries accurately', () {
      final date = DateTime(2026, 12, 21, 14, 35); // Monday
      expect(DateFormatter.startOfDay(date), DateTime(2026, 12, 21));
      expect(DateFormatter.startOfWeek(date), DateTime(2026, 12, 21));
      expect(DateFormatter.startOfMonth(date), DateTime(2026, 12, 1));
      expect(DateFormatter.endOfMonth(date).day, 31);
    });
  });

  group('AppLogger & Failure mapping', () {
    test('redacts sensitive keys recursively', () {
      final sanitized = AppLogger.sanitize({
        'storeName': 'Kopi Nusantara',
        'pin': '123456',
        'backupPassphrase': 'secret',
        'nested': {
          'pinHash': 'abc',
          'salt': 'xyz',
          'itemsCount': 3,
        },
      });

      expect(sanitized['storeName'], 'Kopi Nusantara');
      expect(sanitized['pin'], '[REDACTED]');
      expect(sanitized['backupPassphrase'], '[REDACTED]');
      final nested = sanitized['nested']! as Map<String, Object?>;
      expect(nested['pinHash'], '[REDACTED]');
      expect(nested['salt'], '[REDACTED]');
      expect(nested['itemsCount'], 3);
    });

    test('maps typed AppException into Failure subclasses', () {
      final failure = Failure.fromError(
        const ValidationException('Harga jual tidak valid'),
      );
      expect(failure, isA<ValidationFailure>());
      expect(failure.message, 'Harga jual tidak valid');
    });
  });
}
