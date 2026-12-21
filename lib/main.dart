import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catat_laris/app/app.dart';
import 'package:catat_laris/app/theme/theme_provider.dart';
import 'package:catat_laris/core/logging/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    AppLogger.error(
      'Unhandled Flutter framework error',
      tag: 'Bootstrap',
      error: details.exception,
      stackTrace: details.stack,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error(
      'Unhandled platform error',
      tag: 'Bootstrap',
      error: error,
      stackTrace: stack,
    );
    return true;
  };

  await initializeDateFormatting('id_ID');

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (e, st) {
    AppLogger.warning(
      'SharedPreferences tidak tersedia saat inisialisasi',
      tag: 'Bootstrap',
      error: e,
      stackTrace: st,
    );
  }

  AppLogger.info('Memulai aplikasi Catat Laris (mode offline-first)', tag: 'Bootstrap');

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const CatatLarisApp(),
    ),
  );
}
