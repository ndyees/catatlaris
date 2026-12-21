import 'package:catat_laris/core/errors/app_exception.dart';

/// Representasi error ramah-pengguna untuk lapisan Presentation.
sealed class Failure {
  const Failure(this.message, {this.code});

  final String message;
  final String? code;

  factory Failure.fromError(Object error) {
    return switch (error) {
      ValidationException(:final message, :final code, :final fieldErrors) =>
        ValidationFailure(message, code: code, fieldErrors: fieldErrors),
      DatabaseAppException(:final message, :final code) =>
        DatabaseFailure(message, code: code),
      AuthAppException(:final message, :final code, :final lockoutRemaining) =>
        AuthFailure(
          message,
          code: code,
          lockoutRemaining: lockoutRemaining,
        ),
      BackupAppException(:final message, :final code) =>
        BackupFailure(message, code: code),
      NetworkAppException(:final message, :final code) =>
        NetworkFailure(message, code: code),
      NotFoundException(:final message, :final code) =>
        NotFoundFailure(message, code: code),
      _ => const UnexpectedFailure(
          'Terjadi kesalahan tak terduga. Silakan coba lagi.',
        ),
    };
  }
}

final class ValidationFailure extends Failure {
  const ValidationFailure(
    super.message, {
    super.code,
    this.fieldErrors = const {},
  });

  final Map<String, String> fieldErrors;
}

final class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message, {super.code});
}

final class AuthFailure extends Failure {
  const AuthFailure(
    super.message, {
    super.code,
    this.lockoutRemaining,
  });

  final Duration? lockoutRemaining;
}

final class BackupFailure extends Failure {
  const BackupFailure(super.message, {super.code});
}

final class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.code});
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message, {super.code});
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message, {super.code});
}
