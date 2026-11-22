import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'src/screens/auth/login_screen.dart';
import 'src/screens/home/home_screen.dart';
import 'src/screens/system/maintenance_screen.dart';
import 'src/services/auth/auth_service.dart';
import 'src/services/theme/theme_provider.dart';
import 'src/services/notifications/push_notification_service.dart';
import 'src/services/api/api_service.dart';
import 'src/services/system/performance_service.dart';
import 'src/services/theme/seasonal_service.dart';
import 'src/services/system/managed_media_service.dart';
import 'src/services/sync/background_sync_service.dart';
import 'src/services/system/app_refresh_service.dart';
import 'src/services/offline/bluetooth_offline_service.dart';
import 'src/services/system/accessibility_preferences.dart';
import 'src/theme/app_theme.dart';
import 'src/widgets/common/managed_animation_image.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 100;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 * 1024 * 1024;
  usePathUrlStrategy();

  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  final firebaseReadyFuture = () async {
    if (kIsWeb) return false;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      return true;
    } catch (e) {
      debugPrint('Firebase init skipped: $e');
      return false;
    }
  }();
  final authFuture = AuthService.init();
  final themeFuture = ThemeProvider.create();
  final performanceFuture = PerformanceService.instance.initialize();
  final accessibilityFuture = AccessibilityPreferences.load();
  final seasonalFuture = SeasonalService.init();

  final firebaseReady = await firebaseReadyFuture;
  final authService = await authFuture;
  unawaited(BluetoothOfflineSyncService.instance.flushQueue());
  unawaited(ManagedMediaService.initialize());
  final themeProvider = await themeFuture;
  await Future.wait<void>([
    performanceFuture,
    accessibilityFuture,
    seasonalFuture,
  ]);
  BackgroundSyncService.instance.init();

  final uid = authService.currentUserId;
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: authService),
        ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
        ChangeNotifierProvider<PerformanceService>.value(
            value: PerformanceService.instance),
      ],
      child: const KiruxApp(),
    ),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(() async {
      try {
        if (firebaseReady) {
          await PushNotificationService.init();
        } else {
          await PushNotificationService.initLocalOnly();
        }
        if (uid != null) {
          PushNotificationService.listenForRealtimeNotifications(uid);
        }
      } catch (e) {
        debugPrint('Push initialization skipped: $e');
      }
    }());
  });
}

class KiruxApp extends StatefulWidget {
  const KiruxApp({super.key});

  @override
  State<KiruxApp> createState() => _KiruxAppState();
}

class _KiruxAppState extends State<KiruxApp> with WidgetsBindingObserver {
  late final AuthService _authService;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _authService = context.read<AuthService>();
    _wasAuthenticated = _authService.isAuthenticated;
    _authService.addListener(_handleAuthStateChanged);
    WidgetsBinding.instance.addObserver(this);
    _applyImmersiveMode();
  }

  void _handleAuthStateChanged() {
    final isAuthenticated = _authService.isAuthenticated;
    final loggedOut = _wasAuthenticated && !isAuthenticated;
    _wasAuthenticated = isAuthenticated;
    if (!loggedOut) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = PushNotificationService.navigatorKey.currentState;
      if (navigator == null || !mounted) return;
      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    });
  }

  @override
  void dispose() {
    _authService.removeListener(_handleAuthStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _applyImmersiveMode();
      AppRefreshService.instance.onAppResumed();
      final auth = context.read<AuthService>();
      if (auth.isAuthenticated) unawaited(auth.ensureSessionFresh());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      AppRefreshService.instance.onAppPaused();
    }
  }

  void _applyImmersiveMode() {
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final perf = Provider.of<PerformanceService>(context);
    final routeDur = perf.routeTransition;

    return MaterialApp(
      title: 'Kirux',
      debugShowCheckedModeBanner: false,
      theme: themeProvider.currentThemeData,
      darkTheme: themeProvider.currentThemeData,
      themeMode: themeProvider.themeMode,
      home: const SplashScreen(),
      themeAnimationDuration: routeDur,
      navigatorKey: PushNotificationService.navigatorKey,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      builder: (context, child) {
        Widget content = child ?? const SizedBox();
        final media = MediaQuery.of(context);
        return ValueListenableBuilder<AccessibilityOptions>(
          valueListenable: AccessibilityPreferences.options,
          builder: (context, accessibility, _) {
            var appTheme = themeProvider.currentThemeData;
            final colors = appTheme.extension<AppColors>();
            if (accessibility.highContrast && colors != null) {
              final dark = colors.isDark;
              final highContrastColors = colors.copyWith(
                bg: dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
                surface: dark ? const Color(0xFF050505) : Colors.white,
                card: dark ? const Color(0xFF080808) : Colors.white,
                cardElevated:
                    dark ? const Color(0xFF151515) : const Color(0xFFF7F7F7),
                text: dark ? Colors.white : Colors.black,
                subtext:
                    dark ? const Color(0xFFE6E6E6) : const Color(0xFF292929),
                border:
                    dark ? const Color(0xFFBDBDBD) : const Color(0xFF595959),
                divider:
                    dark ? const Color(0xFF777777) : const Color(0xFF777777),
                inputBg: dark ? const Color(0xFF101010) : Colors.white,
                chipBg:
                    dark ? const Color(0xFF202020) : const Color(0xFFF0F0F0),
                primary:
                    dark ? const Color(0xFF80FFB4) : const Color(0xFF00572F),
                primaryDark:
                    dark ? const Color(0xFF80FFB4) : const Color(0xFF004322),
                primaryLight:
                    dark ? const Color(0xFFB4FFD1) : const Color(0xFFDDF5E8),
                primaryGradient: LinearGradient(colors: [
                  dark ? const Color(0xFF80FFB4) : const Color(0xFF00572F),
                  dark ? const Color(0xFF80FFB4) : const Color(0xFF00572F),
                ]),
                accentGradient: LinearGradient(colors: [
                  dark ? const Color(0xFF80FFB4) : const Color(0xFF00572F),
                  dark ? const Color(0xFF80FFB4) : const Color(0xFF00572F),
                ]),
              ) as AppColors;
              appTheme = appTheme.copyWith(
                scaffoldBackgroundColor: highContrastColors.bg,
                canvasColor: highContrastColors.surface,
                cardColor: highContrastColors.card,
                dividerColor: highContrastColors.divider,
                colorScheme: appTheme.colorScheme.copyWith(
                  surface: highContrastColors.surface,
                  onSurface: highContrastColors.text,
                  outline: highContrastColors.border,
                  onSurfaceVariant: highContrastColors.subtext,
                  primary: highContrastColors.primary,
                  onPrimary: dark ? Colors.black : Colors.white,
                ),
                textTheme: appTheme.textTheme.apply(
                  bodyColor: highContrastColors.text,
                  displayColor: highContrastColors.text,
                ),
                extensions: <ThemeExtension<dynamic>>[highContrastColors],
              );
            }
            final isDark = themeProvider.isDark;
            final background = appTheme.scaffoldBackgroundColor;
            final screenWidth = media.size.width;
            if (screenWidth > 720) {
              content = Scaffold(
                backgroundColor: background,
                body: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 720),
                    decoration: BoxDecoration(
                      color: background,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.32 : 0.08),
                          blurRadius: 36,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                    child: content,
                  ),
                ),
              );
            }
            final systemScale = media.textScaler.scale(1);
            return Theme(
              data: appTheme,
              child: MediaQuery(
                data: media.copyWith(
                  textScaler:
                      TextScaler.linear(systemScale * accessibility.textScale),
                  highContrast:
                      accessibility.highContrast || media.highContrast,
                ),
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness:
                        isDark ? Brightness.light : Brightness.dark,
                    statusBarBrightness:
                        isDark ? Brightness.dark : Brightness.light,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarIconBrightness:
                        isDark ? Brightness.light : Brightness.dark,
                  ),
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (_) =>
                        AppRefreshService.instance.recordUserActivity(),
                    onPointerMove: (_) =>
                        AppRefreshService.instance.recordUserActivity(),
                    onPointerUp: (_) =>
                        AppRefreshService.instance.recordUserActivity(),
                    child: content,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    final dur = PerformanceService.instance.animNormal;
    _ctrl = AnimationController(
        vsync: this,
        duration: dur == Duration.zero
            ? const Duration(milliseconds: 1)
            : const Duration(milliseconds: 1400));
    _fade = CurvedAnimation(
        parent: _ctrl, curve: const Interval(0.0, 0.6, curve: Curves.easeIn));
    _scale = CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOutBack));
    _glow = CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.2, 1.0, curve: Curves.easeInOut));
    _ctrl.forward();
    _checkAuth();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;

    try {
      final maintenance = await ApiService.getMaintenanceStatus();
      if (maintenance['enabled'] == true && mounted) {
        final msg = maintenance['message']?.toString() ?? '';
        final dur = PerformanceService.instance.routeTransition;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => MaintenanceScreen(message: msg),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: dur,
          ),
        );
        return;
      }
    } catch (_) {}
    if (!mounted) return;

    final auth = Provider.of<AuthService>(context, listen: false);
    final isLoggedIn = await auth.checkLoggedIn();

    if (!mounted) return;

    final dur = PerformanceService.instance.routeTransition;

    if (isLoggedIn) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const HomeScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: dur,
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const LoginScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: dur,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final useHalloweenSplash = SeasonalService.isEnabled &&
        SeasonalService.getCurrentEvent().type == SeasonalThemeType.halloween;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: FadeTransition(
        opacity: _fade,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scale,
                child: AnimatedBuilder(
                  animation: _glow,
                  builder: (context, child) {
                    final glow = _glow.value;
                    return Container(
                      width: 232,
                      height: 232,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(116),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00C853)
                                .withValues(alpha: 0.35 * glow),
                            blurRadius: 44 * glow,
                            spreadRadius: 3 * glow,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: child,
                    );
                  },
                  child: ManagedAnimationImage(
                    mediaKey:
                        useHalloweenSplash ? 'splash_halloween' : 'splash',
                    fallbackAsset: useHalloweenSplash
                        ? 'assets/images/kirux-halloween-loop.gif'
                        : 'assets/images/kirux-original-loop.gif',
                    width: 220,
                    height: 220,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FadeTransition(
                opacity: _glow,
                child: const Text(
                  'KIRUX',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
