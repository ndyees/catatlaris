/// Hierarki exception terstruktur untuk seluruh lapisan aplikasi Catat Laris.
sealed class AppException implements Exception {
  const AppException(
    this.message, {
    this.code,
    this.cause,
    this.stackTrace,
  });

  final String message;
  final String? code;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() =>
      '$runtimeType(${code != null ? '[$code] ' : ''}$message)';
}

final class ValidationException extends AppException {
  const ValidationException(
    super.message, {
    super.code,
    this.fieldErrors = const {},
  });

  final Map<String, String> fieldErrors;
}

final class DatabaseAppException extends AppException {
  const DatabaseAppException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

final class AuthAppException extends AppException {
  const AuthAppException(
    super.message, {
    super.code,
    this.lockoutRemaining,
  });

  final Duration? lockoutRemaining;
}

final class BackupAppException extends AppException {
  const BackupAppException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

final class NetworkAppException extends AppException {
  const NetworkAppException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

final class NotFoundException extends AppException {
  const NotFoundException(
    super.message, {
    super.code,
  });
}
