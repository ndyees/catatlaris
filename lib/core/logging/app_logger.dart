import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Logger terstruktur yang secara otomatis menyensor informasi sensitif
/// (PIN, password, passphrase, hash, salt, recovery key, token) sesuai PRD §12.3.
abstract final class AppLogger {
  static const String _loggerName = 'CatatLaris';

  static final RegExp _sensitiveKeyPattern = RegExp(
    r'(pin|password|passphrase|secret|token|salt|hash|recovery|anon_key|api_key)',
    caseSensitive: false,
  );

  static void debug(String message, {String? tag, Map<String, Object?>? data}) {
    if (!kDebugMode) return;
    _log('DEBUG', message, tag: tag, data: data, level: 500);
  }

  static void info(String message, {String? tag, Map<String, Object?>? data}) {
    _log('INFO', message, tag: tag, data: data, level: 800);
  }

  static void warning(
    String message, {
    String? tag,
    Map<String, Object?>? data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      'WARN',
      message,
      tag: tag,
      data: data,
      error: error,
      stackTrace: stackTrace,
      level: 900,
    );
  }

  static void error(
    String message, {
    String? tag,
    Map<String, Object?>? data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      'ERROR',
      message,
      tag: tag,
      data: data,
      error: error,
      stackTrace: stackTrace,
      level: 1000,
    );
  }

  static Map<String, Object?> sanitize(Map<String, Object?> input) {
    final sanitized = <String, Object?>{};
    for (final entry in input.entries) {
      if (_sensitiveKeyPattern.hasMatch(entry.key)) {
        sanitized[entry.key] = '[REDACTED]';
      } else if (entry.value is Map<String, Object?>) {
        sanitized[entry.key] = sanitize(entry.value! as Map<String, Object?>);
      } else {
        sanitized[entry.key] = entry.value;
      }
    }
    return sanitized;
  }

  static void _log(
    String severity,
    String message, {
    required int level,
    String? tag,
    Map<String, Object?>? data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final prefix = tag != null ? '[$severity][$tag]' : '[$severity]';
    final payload = data != null && data.isNotEmpty ? ' ${sanitize(data)}' : '';
    developer.log(
      '$prefix $message$payload',
      name: _loggerName,
      level: level,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
