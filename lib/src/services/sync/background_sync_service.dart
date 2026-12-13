import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_service.dart';
import '../auth/auth_service.dart';
import '../../models/notifications/notification_model.dart';
import '../notifications/push_notification_service.dart';

/// Keeps the foreground notification list in sync. Delivery while the app is
/// backgrounded or terminated is handled by Firebase Cloud Messaging, not by
/// a persistent timer or a hidden service.
class BackgroundSyncService with WidgetsBindingObserver {
  static final BackgroundSyncService instance = BackgroundSyncService._();
  BackgroundSyncService._();

  Timer? _syncTimer;
  bool _isSyncing = false;
  DateTime? _lastSyncTime;

  void init() {
    if (kIsWeb) return;
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _ensureSyncTimerActive();
    }
  }

  /// Android-only battery optimization prompt. iOS handles background work.
  Future<void> checkAndPromptIfNeeded(BuildContext context) async {}

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    if (state == AppLifecycleState.paused) {
      unawaited(_triggerSyncOnce());
      _syncTimer?.cancel();
      _syncTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      unawaited(PushNotificationService.refreshRegistration());
      unawaited(_triggerSyncOnce());
      _ensureSyncTimerActive();
    }
  }

  void _ensureSyncTimerActive() {
    if (_syncTimer?.isActive == true) return;
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      unawaited(_triggerSyncOnce());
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
      if (uid == null) return;

      final prefs = await SharedPreferences.getInstance();
      final cursorKey = 'kirux_bg_notif_sync_cursor_ms_$uid';
      final cursor = prefs.getInt(cursorKey);
      final initialWindow =
          now.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch;
      final oldestAllowed = cursor == null
          ? initialWindow
          : (cursor - const Duration(seconds: 2).inMilliseconds)
              .clamp(initialWindow, now.millisecondsSinceEpoch);
      final notifications = <NotificationModel>[];
      for (var offset = 0; offset < 500; offset += 100) {
        final page = await ApiService.getNotifications(
          uid,
          limit: 100,
          offset: offset,
        );
        notifications.addAll(page);
        if (page.length < 100 ||
            page.isEmpty ||
            page.last.createdAt.millisecondsSinceEpoch < oldestAllowed) {
          break;
        }
      }
      final pending = notifications
          .where((notification) =>
              !notification.isRead &&
              notification.createdAt.millisecondsSinceEpoch >= oldestAllowed)
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final batch = pending.take(10).toList();

      for (final notification in batch) {
        final title = notification.title?.isNotEmpty == true
            ? notification.title!
            : (notification.actorUsername.isNotEmpty
                ? 'Kirux · @${notification.actorUsername}'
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
        await prefs.setInt(
          cursorKey,
          notification.createdAt.millisecondsSinceEpoch,
        );
      }
      if (batch.isEmpty) {
        await prefs.setInt(cursorKey, now.millisecondsSinceEpoch);
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
            '[NotificationSync] Foreground sync failed: ${error.runtimeType}');
      }
    } finally {
      _isSyncing = false;
    }
  }
}
