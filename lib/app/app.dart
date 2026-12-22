import 'dart:async';

import 'package:catat_laris/app/router/app_router.dart';
import 'package:catat_laris/app/theme/app_theme.dart';
import 'package:catat_laris/app/theme/theme_provider.dart';
import 'package:catat_laris/core/constants/app_constants.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/logging/app_logger.dart';
import 'package:catat_laris/features/authentication/presentation/auth_controller.dart';
import 'package:catat_laris/features/backup/data/backup_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget aplikasi Catat Laris dengan lokalisasi Indonesia,
/// tema adaptif Light/Dark, GoRouter, dan pengawas auto-lock PIN.
class CatatLarisApp extends ConsumerStatefulWidget {
  const CatatLarisApp({super.key});

  @override
  ConsumerState<CatatLarisApp> createState() => _CatatLarisAppState();
}

class _CatatLarisAppState extends ConsumerState<CatatLarisApp>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        unawaited(ref.read(authControllerProvider.notifier).initialize());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_maybeRunAutoBackup());
      }
    });
  }

  Future<void> _maybeRunAutoBackup() async {
    try {
      final db = ref.read(appDatabaseProvider);
      if (db.isInMemory) return;
      await ref.read(backupServiceProvider).runAutoBackupIfDue();
    } catch (e) {
      AppLogger.warning(
        'Auto-backup saat aplikasi aktif dilewati karena kendala teknis',
        tag: 'Backup',
        data: {'error': e.toString()},
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && _backgroundedAt != null) {
      final elapsed = DateTime.now().difference(_backgroundedAt!);
      _backgroundedAt = null;
      ref.read(authControllerProvider.notifier).onAppResumedAfter(elapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isAuthInitialized = ref.watch(
      authControllerProvider.select((s) => s.isInitialized),
    );
    final isStoreLoading = ref.watch(
      storeProfileProvider.select((s) => s.isLoading),
    );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) =>
          ref.read(authControllerProvider.notifier).recordUserActivity(),
      child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [
          Locale('id', 'ID'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
        builder: (context, child) {
          if (!isAuthInitialized || isStoreLoading) {
            return const _StartupSplashScreen();
          }
          return child ?? const SizedBox.shrink();
        },
      ),
    );
  }
}

/// Layar pembuka singkat saat status kunci PIN sedang dimuat dari penyimpanan aman
/// agar isi Dashboard tidak pernah terlihat sekilas sebelum LockScreen tampil.
class _StartupSplashScreen extends StatelessWidget {
  const _StartupSplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(
            'assets/images/logo.png',
            width: 84,
            height: 84,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
