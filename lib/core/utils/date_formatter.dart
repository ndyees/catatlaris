import 'package:intl/intl.dart';

/// Utilitas tanggal dan periode berdasarkan tanggal & zona waktu perangkat (PRD §4.1).
abstract final class DateFormatter {
  static String formatDate(DateTime dateTime) {
    return DateFormat('dd MMM yyyy', 'id_ID').format(dateTime.toLocal());
  }

  static String formatDateFull(DateTime dateTime) {
    return DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(dateTime.toLocal());
  }

  static String formatDateTime(DateTime dateTime) {
    return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dateTime.toLocal());
  }

  static String formatTime(DateTime dateTime) {
    return DateFormat('HH:mm', 'id_ID').format(dateTime.toLocal());
  }

  static String formatShortDate(DateTime dateTime) {
    return DateFormat('dd/MM/yy', 'id_ID').format(dateTime.toLocal());
  }

  static String formatFileTimestamp(DateTime dateTime) {
    return DateFormat('yyyyMMdd_HHmmss').format(dateTime.toLocal());
  }

  static DateTime startOfDay(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime endOfDay(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(local.year, local.month, local.day, 23, 59, 59, 999);
  }

  static DateTime startOfWeek(DateTime dateTime) {
    final start = startOfDay(dateTime);
    final diff = start.weekday - DateTime.monday;
    return start.subtract(Duration(days: diff));
  }

  static DateTime endOfWeek(DateTime dateTime) {
    final start = startOfWeek(dateTime);
    return endOfDay(start.add(const Duration(days: 6)));
  }

  static DateTime startOfMonth(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(local.year, local.month);
  }

  static DateTime endOfMonth(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateTime(local.year, local.month + 1, 0, 23, 59, 59, 999);
  }
}
