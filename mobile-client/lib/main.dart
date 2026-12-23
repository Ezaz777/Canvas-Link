import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'services/auth_service.dart';
import 'services/ad_service.dart';
import 'workers/wallpaper_worker.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/onboarding_screen.dart';
import 'utils/haptics.dart';
import 'utils/pinterest_theme.dart';
import 'utils/settings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Fonts are bundled in assets/google_fonts. Never wait on the network to
  // draw text, so the first screen is always instant and works offline.
  GoogleFonts.config.allowRuntimeFetching = false;

  // Set transparent system navigation bar and status bar for edge-to-edge support
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  // Draw the first frame immediately. Storage reads happen after runApp with
  // short timeouts so a slow Keystore can never freeze the launch screen.
  runApp(const WallpaperSyncApp());
}

Future<T> _safeRead<T>(Future<T> future, T fallback,
    {Duration timeout = const Duration(seconds: 2)}) async {
  try {
    return await future.timeout(timeout);
  } catch (_) {
    return fallback;
  }
}

class WallpaperSyncApp extends StatefulWidget {
  const WallpaperSyncApp({super.key});

  @override
  State<WallpaperSyncApp> createState() => _WallpaperSyncAppState();
}

class _WallpaperSyncAppState extends State<WallpaperSyncApp> {
  bool _isReady = false;
  bool _isLoggedIn = false;
  bool _isGuest = false;
  bool _hasSeenOnboarding = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final results = await Future.wait<dynamic>([
      _safeRead(Settings.getThemeMode(), 'system'),
      _safeRead(Settings.hasSeenOnboarding(), false),
      _safeRead(AuthService.isLoggedIn(), false),
      _safeRead(AuthService.isGuest(), false),
      () async {
        try {
          await HapticEngine.init().timeout(const Duration(seconds: 2));
        } catch (_) {}
      }(),
    ]);

    final savedMode = results[0] as String;
    final hasSeenOnboarding = results[1] as bool;
    final isLoggedIn = results[2] as bool;
    final isGuest = results[3] as bool;

    try {
      PinterestTheme.applyThemePreference(savedMode);
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _hasSeenOnboarding = hasSeenOnboarding;
      _isLoggedIn = isLoggedIn;
      _isGuest = isGuest;
      _isReady = true;
    });

    // Initialize heavy services (AdMob SDK & WorkManager) after the UI is up.
    unawaited(_initBackgroundServices(isLoggedIn, isGuest));
  }

  Future<void> _initBackgroundServices(bool isLoggedIn, bool isGuest) async {
    try {
      await AdService.instance.initialize();
    } catch (_) {}

    try {
      await WallpaperWorker.initialize();
      // Background sync needs a Pinterest account. Guests use bundled art only.
      if (isLoggedIn && !isGuest) {
        await WallpaperWorker.registerPeriodicSync();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: PinterestTheme.themeModeNotifier,
      builder: (context, themeMode, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: PinterestTheme.amoledNotifier,
          builder: (context, isAmoled, _) {
            return MaterialApp(
              title: 'Pinterest Auto Wallpaper',
              debugShowCheckedModeBanner: false,
              theme: PinterestTheme.lightTheme,
              darkTheme: isAmoled ? PinterestTheme.amoledTheme : PinterestTheme.darkTheme,
              themeMode: themeMode,
              builder: (context, child) {
                // Keep text inside layout bounds even when the system font
                // size is set to very large values.
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(
                    textScaler: media.textScaler.clamp(
                      minScaleFactor: 0.9,
                      maxScaleFactor: 1.2,
                    ),
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: !_isReady
                  ? const _LaunchSplash()
                  : !_hasSeenOnboarding
                      ? const OnboardingScreen()
                      : (_isLoggedIn || _isGuest)
                          ? const MainShellScreen()
                          : const LoginScreen(),
            );
          },
        );
      },
    );
  }
}

/// Lightweight first frame shown while local settings load (usually < 100 ms).
class _LaunchSplash extends StatelessWidget {
  const _LaunchSplash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PinterestTheme.surfaceSoft,
      body: Center(
        child: Image.asset(
          'assets/logo.png',
          width: 88,
          height: 88,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
