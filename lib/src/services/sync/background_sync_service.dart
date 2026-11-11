import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../api/api_service.dart';
import '../auth/auth_service.dart';
import '../notifications/push_notification_service.dart';

class BackgroundSyncService with WidgetsBindingObserver {
  static final BackgroundSyncService instance = BackgroundSyncService._();
  BackgroundSyncService._();

  Timer? _bgSyncTimer;
  bool _isSyncing = false;
  DateTime? _lastSyncTime;

  static const String _prefPromptedKey = 'kirux_bg_prompted_timestamp';
  static const String _prefEnabledKey = 'kirux_bg_work_enabled';

  void init() {
    if (kIsWeb) return;
    WidgetsBinding.instance.addObserver(this);
    startPeriodicSync();
    debugPrint('[BackgroundSyncService] Inicializado correctamente.');
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bgSyncTimer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    debugPrint('[BackgroundSyncService] Lifecycle cambiado a: $state');
    if (state == AppLifecycleState.paused) {
      _triggerSyncOnce();
      _bgSyncTimer?.cancel();
      _bgSyncTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      unawaited(PushNotificationService.refreshRegistration());
      _triggerSyncOnce();
      _ensureSyncTimerActive();
    }
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      return status.isGranted;
    } catch (e) {
      debugPrint(
          '[BackgroundSyncService] Error al verificar optimización de batería: $e');
      return false;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final status = await Permission.ignoreBatteryOptimizations.request();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefEnabledKey, status.isGranted);
      return status.isGranted;
    } catch (e) {
      debugPrint(
          '[BackgroundSyncService] Error al solicitar permiso de batería: $e');
      return false;
    }
  }

  Future<void> openSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      debugPrint('[BackgroundSyncService] Error abriendo ajustes: $e');
    }
  }

  Future<bool> promptBatteryOptimization(BuildContext context) async {
    if (kIsWeb || !Platform.isAndroid) return true;

    final isIgnored = await isBatteryOptimizationIgnored();
    if (isIgnored) return true;

    if (!context.mounted) return false;
    final colors = AppColors.of(context);

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 30,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [colors.primary, colors.secondary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.bolt_rounded,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Segundo Plano Activo',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Mantén Kirux conectado siempre',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.subtext,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.inputBg,
                  borderRadius: BorderRadius.circular(18),
                  border:
                      Border.all(color: colors.border.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    _buildFeatureRow(
                      Icons.mark_chat_unread_rounded,
                      'Mensajes y DMs al instante',
                      'Recibe avisos de mensajes incluso si la app está cerrada.',
                      colors,
                    ),
                    const SizedBox(height: 12),
                    _buildFeatureRow(
                      Icons.notifications_active_rounded,
                      'Notificaciones en tiempo real',
                      'Likes, comentarios, reposts y menciones sin retrasos.',
                      colors,
                    ),
                    const SizedBox(height: 12),
                    _buildFeatureRow(
                      Icons.battery_charging_full_rounded,
                      'Sin restricciones de batería',
                      'Evita que el sistema operativo congele o mate el proceso.',
                      colors,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.subtext,
                        side: BorderSide(color: colors.border),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Más tarde',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_rounded, size: 18),
                          SizedBox(width: 6),
                          Text('Permitir',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );

    if (result == true) {
      final granted = await requestIgnoreBatteryOptimizations();
      return granted;
    }
    return false;
  }

  Future<void> checkAndPromptIfNeeded(BuildContext context) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final isIgnored = await isBatteryOptimizationIgnored();
      if (isIgnored) return;

      final prefs = await SharedPreferences.getInstance();
      final lastPrompted = prefs.getInt(_prefPromptedKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      if (now - lastPrompted > const Duration(days: 2).inMilliseconds) {
        await prefs.setInt(_prefPromptedKey, now);
        if (context.mounted) {
          await promptBatteryOptimization(context);
        }
      }
    } catch (e) {
      debugPrint('[BackgroundSyncService] Error en checkAndPromptIfNeeded: $e');
    }
  }

  static Widget _buildFeatureRow(
    IconData icon,
    String title,
    String subtitle,
    AppColors colors,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colors.primary, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: colors.subtext,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void startPeriodicSync() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _ensureSyncTimerActive();
    }
  }

  void _ensureSyncTimerActive() {
    if (_bgSyncTimer?.isActive == true) return;
    _bgSyncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      _triggerSyncOnce();
    });
  }

  Future<void> _triggerSyncOnce() async {
    if (_isSyncing) return;
    final now = DateTime.now();
    if (_lastSyncTime != null &&
        now.difference(_lastSyncTime!).inSeconds < 15) {
      return;
    }
    _isSyncing = true;
    _lastSyncTime = now;

    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) {
        _isSyncing = false;
        return;
      }

      final notifs = await ApiService.getNotifications(uid);
      final prefs = await SharedPreferences.getInstance();
      final cursor = prefs.getInt('kirux_bg_notif_sync_cursor_ms');
      final initialWindow =
          now.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch;
      final oldestAllowed = cursor == null
          ? initialWindow
          : (cursor - const Duration(seconds: 2).inMilliseconds)
              .clamp(initialWindow, now.millisecondsSinceEpoch);
      final pending = notifs
          .where((notification) =>
              !notification.isRead &&
              notification.createdAt.millisecondsSinceEpoch >= oldestAllowed)
          .take(10)
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      for (final notification in pending) {
        final title = notification.title?.isNotEmpty == true
            ? notification.title!
            : (notification.actorUsername.isNotEmpty
                ? 'Kirux • @${notification.actorUsername}'
                : notification.defaultTitle);
        await PushNotificationService.showLocalNotification(
          title: title,
          body: notification.text,
          payloadData: {
            'notification_id': notification.id,
            'type': notification.type,
            'post_id': notification.postId,
            'comment_id': notification.commentId,
            'conversation_id': notification.conversationId ??
                (notification.type == 'dm' ? notification.postId : null),
            'message_id': notification.messageId,
            'actor_id': notification.actorId,
          },
        );
      }
      await prefs.setInt(
          'kirux_bg_notif_sync_cursor_ms', now.millisecondsSinceEpoch);
    } catch (e) {
      debugPrint(
          '[BackgroundSyncService] Error durante sincronización en segundo plano: $e');
    } finally {
      _isSyncing = false;
    }
  }
}
