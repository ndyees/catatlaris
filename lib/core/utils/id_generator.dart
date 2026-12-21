import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// Generator UUID v4 dan nomor referensi dokumen operasional.
abstract final class IdGenerator {
  static const Uuid _uuid = Uuid();

  static String newId() => _uuid.v4();

  /// Format nomor transaksi: `CL-YYYYMMDD-0001`.
  static String buildInvoiceNumber(DateTime date, int sequence) {
    final datePart = DateFormat('yyyyMMdd').format(date.toLocal());
    final seqPart = sequence.toString().padLeft(4, '0');
    return 'CL-$datePart-$seqPart';
  }

  /// Format nomor refund: `RF-YYYYMMDD-0001`.
  static String buildRefundNumber(DateTime date, int sequence) {
    final datePart = DateFormat('yyyyMMdd').format(date.toLocal());
    final seqPart = sequence.toString().padLeft(4, '0');
    return 'RF-$datePart-$seqPart';
  }
}
