import 'dart:async';
import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/chat/conversation_model.dart';
import '../../screens/home/home_screen.dart' show CommentsSheet;
import '../../screens/profile/profile_screen.dart';
import '../../screens/chat/dms_screen.dart';
import '../../screens/system/maintenance_screen.dart';
import '../../config/app_config.dart';
import '../auth/auth_service.dart';
import '../system/update_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  debugPrint(
      '[PushNotificationService] Background message received: id=${message.messageId}, hasNotif=${message.notification != null}, hasData=${message.data.isNotEmpty}');

  try {
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: darwin);
    await PushNotificationService._local.initialize(settings: settings);

    await PushNotificationService._createAndroidChannels();
  } catch (e) {
    debugPrint(
        '[PushNotificationService] Error initializing local notifications in background isolate: $e');
  }

  if (message.notification == null && message.data.isNotEmpty) {
    final data = Map<String, dynamic>.from(message.data);
    data.putIfAbsent('notification_id', () => message.messageId ?? '');
    final title = data['title']?.toString() ?? 'Kirux';
    final body = data['body']?.toString() ?? data['content']?.toString() ?? '';
    if (title.isNotEmpty || body.isNotEmpty) {
      await PushNotificationService.showLocalNotification(
        title: title,
        body: body,
        payloadData: data,
      );
    }
  } else if (message.notification != null) {
    // FCM displays notification payloads itself in the background. Remember
    // their stable server ID so the periodic API sync does not show them again.
    final notificationId = message.data['notification_id']?.toString() ??
        message.data['id']?.toString() ??
        message.messageId ??
        '';
    if (notificationId.isNotEmpty) {
      await PushNotificationService._rememberDisplayedNotificationId(
        notificationId,
      );
    }
  }
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  static const _channelId = 'kirux_notifications';
  static const _channelName = 'Kirux';
  static const _channelDesc = 'Notificaciones de Kirux';
  static const _socialChannelId = 'kirux_social';
  static const _messagesChannelId = 'kirux_messages';
  static const _systemChannelId = 'kirux_system';
  static const _shownNotificationIdsKey = 'kirux_shown_notification_ids_v1';
  static const _recentNotificationEventsKey =
      'kirux_recent_notification_events_v1';
  static const Duration _notificationDedupWindow = Duration(minutes: 15);
  static const int _maxStoredNotificationIds = 2000;

  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();
  static GlobalKey<NavigatorState> get navigatorKey => _navigatorKey;

  static final Set<String> _notificationDisplayInFlight = <String>{};

  static Map<String, dynamic>? _pendingNotificationData;
  static bool _fcmInitialized = false;
  static StreamSubscription<String>? _tokenRefreshSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;
  static StreamSubscription<RemoteMessage>? _openedMessageSubscription;
  static Future<void>? _tokenRegistrationInFlight;
  static String? _lastRegisteredToken;
  static String? _lastRegisteredUserId;
  static bool _isLoggingOut = false;

  static String _categoryForType(String type) {
    if (const {'dm', 'message', 'dm_accepted'}.contains(type)) {
      return 'messages';
    }
    if (const {
      'maintenance',
      'system',
      'update',
      'app_update',
      'announcement',
      'broadcast',
      'achievement',
    }.contains(type)) {
      return 'system';
    }
    return 'social';
  }

  static String _channelForType(String type) {
    switch (_categoryForType(type)) {
      case 'messages':
        return _messagesChannelId;
      case 'system':
        return _systemChannelId;
      default:
        return _socialChannelId;
    }
  }

  static String _channelNameForType(String type) {
    switch (_categoryForType(type)) {
      case 'messages':
        return 'Kirux • Mensajes';
      case 'system':
        return 'Kirux • Sistema';
      default:
        return 'Kirux • Social';
    }
  }

  static String? _preferenceKeyForType(String type) {
    switch (type) {
      case 'like':
        return 'notif_likes';
      case 'comment':
      case 'reply':
        return 'notif_comments';
      case 'follow':
        return 'notif_follows';
      case 'dm':
      case 'message':
      case 'dm_accepted':
        return 'notif_dms';
      case 'mention':
      case 'mention_comment':
        return 'notif_mentions';
      case 'new_post':
      case 'post':
      case 'update':
      case 'app_update':
      case 'announcement':
      case 'broadcast':
        return 'notif_updates';
      default:
        return null;
    }
  }

  static bool _isCriticalType(String type) =>
      type == 'maintenance' || type == 'security';

  static int? _minutesOfDay(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  static bool _isQuietNow(SharedPreferences prefs) {
    if (prefs.getBool('quiet_hours_enabled') != true) return false;
    final start = _minutesOfDay(prefs.getString('quiet_hours_start'));
    final end = _minutesOfDay(prefs.getString('quiet_hours_end'));
    if (start == null || end == null || start == end) return false;
    final now = DateTime.now().hour * 60 + DateTime.now().minute;
    return start < end ? now >= start && now < end : now >= start || now < end;
  }

  static Future<void> syncNotificationPreferences(
      Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in const [
        'notif_likes',
        'notif_comments',
        'notif_follows',
        'notif_dms',
        'notif_mentions',
        'notif_updates',
        'quiet_hours_enabled',
      ]) {
        final value = data[key];
        final defaultValue = key == 'quiet_hours_enabled' ? false : true;
        if (value is bool) await prefs.setBool(key, value);
        if (value is num) await prefs.setBool(key, value != 0);
        if (value is String && (value == 'true' || value == 'false')) {
          await prefs.setBool(key, value == 'true');
        }
        if (value == null) await prefs.setBool(key, defaultValue);
      }
      for (final key in const ['quiet_hours_start', 'quiet_hours_end']) {
        final value = data[key]?.toString();
        if (value != null && value.isNotEmpty) {
          await prefs.setString(key, value);
        } else {
          await prefs.setString(
              key, key == 'quiet_hours_start' ? '22:00' : '08:00');
        }
      }
    } catch (error) {
      debugPrint(
          '[PushNotificationService] Could not sync notification preferences: $error');
    }
  }

  static Future<bool> _isNotificationAllowed(String type) async {
    if (_isCriticalType(type)) return true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final preferenceKey = _preferenceKeyForType(type);
    if (preferenceKey != null && prefs.getBool(preferenceKey) == false) {
      return false;
    }
    return !_isQuietNow(prefs);
  }

  static Future<void> _createAndroidChannels() async {
    final androidPlugin = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;
    const defaults = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );
    const social = AndroidNotificationChannel(
      _socialChannelId,
      'Kirux • Social',
      description: 'Likes, comentarios, menciones y seguidores',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );
    const messages = AndroidNotificationChannel(
      _messagesChannelId,
      'Kirux • Mensajes',
      description: 'Mensajes privados y grupos',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );
    const system = AndroidNotificationChannel(
      _systemChannelId,
      'Kirux • Sistema',
      description: 'Avisos del sistema y actualizaciones',
      importance: Importance.defaultImportance,
      playSound: true,
      enableVibration: false,
      showBadge: true,
    );
    for (final channel in [defaults, social, messages, system]) {
      await androidPlugin.createNotificationChannel(channel);
    }
  }

  static int _stableNotificationHash(String value) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(value)) {
      hash = ((hash ^ byte) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static Future<void> _rememberDisplayedNotificationId(String stableId) async {
    if (stableId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final shownIds = prefs.getStringList(_shownNotificationIdsKey) ?? [];
      if (shownIds.contains(stableId)) return;
      shownIds.add(stableId);
      final boundedIds = shownIds.length > _maxStoredNotificationIds
          ? shownIds.sublist(shownIds.length - _maxStoredNotificationIds)
          : shownIds;
      await prefs.setStringList(_shownNotificationIdsKey, boundedIds);
    } catch (error) {
      debugPrint(
          '[PushNotificationService] No se pudo guardar el ID de notificación: $error');
    }
  }

  static Future<void> init() async {
    await _initLocal();
    await _initFCM();
  }

  static Future<void> initLocalOnly() async {
    await _initLocal();
  }

  static Future<void> _initLocal() async {
    if (kIsWeb) return;
    try {
      const android =
          AndroidInitializationSettings('@drawable/ic_notification');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(android: android, iOS: darwin);
      await _local.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
      final launchDetails = await _local.getNotificationAppLaunchDetails();
      final launchResponse = launchDetails?.notificationResponse;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchResponse != null) {
        _onNotificationTap(launchResponse);
      }

      await _createAndroidChannels();
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();

      debugPrint(
          '[PushNotificationService] Local notifications initialized successfully');
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error initializing local notifications: $e\n$stack');
    }
  }

  static Future<void> _initFCM() async {
    if (kIsWeb) return;
    if (_fcmInitialized) return;
    try {
      var settings = await _fcm.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await _fcm.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
      }
      debugPrint(
          '[PushNotificationService] FCM authorization status: ${settings.authorizationStatus}');

      await _saveFcmToken();

      _tokenRefreshSubscription ??= _fcm.onTokenRefresh.listen((newToken) {
        debugPrint('[PushNotificationService] FCM token refreshed.');
        unawaited(_storeFcmToken(newToken));
      });

      _foregroundMessageSubscription ??=
          FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      _openedMessageSubscription ??=
          FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpenedApp);
      _fcmInitialized = true;

      debugPrint('[PushNotificationService] FCM listeners registered');
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error initializing FCM: $e\n$stack');
    }
  }

  static Future<void> onUserLoggedIn(String userId) async {
    _isLoggingOut = false;
    debugPrint(
        '[PushNotificationService] User logged in: $userId. Saving token and subscribing to realtime...');
    await _saveFcmToken();
    listenForRealtimeNotifications(userId);
    executePendingNavigation();
  }

  static Future<void> onUserLoggedOut() async {
    _isLoggingOut = true;
    final pendingRegistration = _tokenRegistrationInFlight;
    if (pendingRegistration != null) {
      try {
        await pendingRegistration;
      } catch (_) {}
    }
    try {
      final authToken = await AuthService.getToken();
      final fcmToken = await _fcm.getToken();
      if (authToken != null && fcmToken != null) {
        final response = await http
            .delete(
                Uri.parse(
                    '${AppConfig.backendUrl}/api/notifications/fcm-token'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $authToken'
                },
                body: jsonEncode({'token': fcmToken}))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) {
          throw Exception('No se pudo desvincular el dispositivo');
        }
      }
    } catch (e) {
      debugPrint('[PushNotificationService] Device unregister: $e');
    }
    try {
      // If the API is temporarily unreachable, invalidate this installation token
      // locally so the previous account cannot keep receiving its notifications.
      await _fcm.deleteToken();
    } catch (e) {
      debugPrint('[PushNotificationService] FCM token deletion failed: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('fcm_token');
    } catch (_) {}
    try {
      await _local.cancelAll();
    } catch (_) {}
    _pendingNotificationData = null;
    _lastRegisteredToken = null;
    _lastRegisteredUserId = null;
  }

  static Future<void> refreshRegistration() => _saveFcmToken();

  static Future<void> _saveFcmToken() async {
    try {
      final token = await _fcm.getToken();
      if (token == null) {
        debugPrint('[PushNotificationService] FCM token is null');
        return;
      }
      debugPrint(
          '[PushNotificationService] FCM token is available for registration.');
      await _storeFcmToken(token);
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error fetching FCM token: $e\n$stack');
    }
  }

  static Future<void> _storeFcmToken(String token) async {
    try {
      if (_isLoggingOut) return;

      final uid = await AuthService.getCurrentUserId();
      if (uid == null) {
        debugPrint('[PushNotificationService] No user logged in yet.');
        return;
      }
      if (_isLoggingOut) return;

      final authToken = await AuthService.getToken();
      if (authToken == null) return;

      if (_lastRegisteredToken == token && _lastRegisteredUserId == uid) return;
      final pending = _tokenRegistrationInFlight;
      if (pending != null) await pending;
      if (_lastRegisteredToken == token && _lastRegisteredUserId == uid) return;
      final registration = _registerFcmToken(token, uid, authToken);
      _tokenRegistrationInFlight = registration;
      try {
        await registration;
      } finally {
        if (identical(_tokenRegistrationInFlight, registration)) {
          _tokenRegistrationInFlight = null;
        }
      }
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error storing FCM token: $e\n$stack');
    }
  }

  static Future<void> _registerFcmToken(
      String token, String userId, String authToken) async {
    const retryDelays = [
      Duration.zero,
      Duration(seconds: 2),
      Duration(seconds: 6),
    ];
    for (var attempt = 0; attempt < retryDelays.length; attempt++) {
      if (retryDelays[attempt] > Duration.zero) {
        await Future<void>.delayed(retryDelays[attempt]);
      }
      try {
        final response = await http
            .post(
              Uri.parse('${AppConfig.backendUrl}/api/notifications/fcm-token'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $authToken'
              },
              body: jsonEncode({'token': token, 'platform': 'android'}),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          _lastRegisteredToken = token;
          _lastRegisteredUserId = userId;
          debugPrint(
              '[PushNotificationService] FCM token registered for the active account.');
          return;
        }
        if (response.statusCode < 500 &&
            response.statusCode != 408 &&
            response.statusCode != 429) {
          debugPrint(
              '[PushNotificationService] Device registration requires a valid session (${response.statusCode}).');
          return;
        }
        throw Exception(
            'No se pudo registrar el dispositivo (${response.statusCode})');
      } catch (error) {
        if (attempt == retryDelays.length - 1) rethrow;
        debugPrint(
            '[PushNotificationService] FCM registration will be retried: $error');
      }
    }
  }

  static void _onForegroundMessage(RemoteMessage message) {
    debugPrint(
        '[PushNotificationService] Foreground message received: ${message.messageId}, hasData=${message.data.isNotEmpty}');
    final data = Map<String, dynamic>.from(message.data);
    data.putIfAbsent('notification_id', () => message.messageId ?? '');
    final title =
        message.notification?.title ?? data['title']?.toString() ?? 'Kirux';
    final body = message.notification?.body ?? data['body']?.toString() ?? '';

    showLocalNotification(
      title: title,
      body: body,
      payloadData: data,
    );
  }

  static void _onMessageOpenedApp(RemoteMessage message) {
    debugPrint('[PushNotificationService] onMessageOpenedApp triggered');
    final type = message.data['type']?.toString() ?? '';
    _handleNotificationNav(type, message.data);
  }

  static void _onNotificationTap(NotificationResponse response) {
    if (response.payload == null || response.payload!.isEmpty) return;
    try {
      final data = jsonDecode(response.payload!) as Map<String, dynamic>;
      final type = data['type']?.toString() ?? '';
      debugPrint(
          '[PushNotificationService] Notification tapped locally with type=$type');
      _handleNotificationNav(type, data);
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error decoding notification tap payload: $e\n$stack');
    }
  }

  static Future<void> checkInitialMessage() async {
    try {
      final message = await _fcm.getInitialMessage();
      if (message != null) {
        debugPrint(
            '[PushNotificationService] App launched from terminated state by FCM notification');
        final type = message.data['type']?.toString() ?? '';
        _handleNotificationNav(type, message.data);
        return;
      }

      executePendingNavigation();
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error checking initial message: $e\n$stack');
    }
  }

  static void executePendingNavigation() {
    if (_pendingNotificationData != null) {
      final data = _pendingNotificationData!;
      final type = data['type']?.toString() ?? '';
      debugPrint(
          '[PushNotificationService] Executing pending notification navigation: type=$type');
      _pendingNotificationData = null;
      _handleNotificationNav(type, data);
    }
  }

  static Future<bool> showLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? payloadData,
    String? payload,
    int? notificationId,
  }) async {
    if (kIsWeb) return false;
    String? displayLockId;
    try {
      final type = payloadData?['type']?.toString() ?? '';
      if (!await _isNotificationAllowed(type)) {
        debugPrint(
            '[PushNotificationService] Notification skipped by category or quiet-hours preference.');
        return false;
      }
      final postId = payloadData?['post_id']?.toString() ?? '';
      final actorId = payloadData?['actor_id']?.toString() ?? '';
      final commentId = payloadData?['comment_id']?.toString() ?? '';
      final messageId = payloadData?['message_id']?.toString() ?? '';
      final notifId = payloadData?['notification_id']?.toString() ??
          payloadData?['id']?.toString() ??
          '';
      final chatId = payloadData?['chat_id']?.toString() ??
          payloadData?['conversation_id']?.toString() ??
          (type == 'dm' ? postId : '');

      final stableId = notifId.isNotEmpty
          ? notifId
          : (type == 'maintenance' ? 'maintenance_${title}_$body' : '');
      final eventKey = 'event_${_stableNotificationHash([
        type,
        postId,
        commentId,
        messageId,
        chatId,
        actorId,
        title.trim(),
        body.trim(),
      ].join('\u001f'))}';

      if (stableId.isNotEmpty && !_notificationDisplayInFlight.add(stableId)) {
        debugPrint(
            '[PushNotificationService] Notification already being displayed: $stableId');
        return false;
      }
      if (stableId.isNotEmpty) displayLockId = stableId;

      final now = DateTime.now();
      final finalPayload =
          payload ?? (payloadData != null ? jsonEncode(payloadData) : null);
      final id = notificationId ??
          _stableNotificationHash(stableId.isNotEmpty ? stableId : eventKey);

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final nowMillis = now.millisecondsSinceEpoch;
      final shownIds = prefs.getStringList(_shownNotificationIdsKey) ?? [];
      if (stableId.isNotEmpty && shownIds.contains(stableId)) {
        debugPrint(
            '[PushNotificationService] Previously displayed notification ignored: $stableId');
        return true;
      }

      final recentEvents = <String, int>{};
      final storedEvents = prefs.getString(_recentNotificationEventsKey);
      if (storedEvents != null && storedEvents.isNotEmpty) {
        try {
          final decoded = jsonDecode(storedEvents);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              final timestamp = int.tryParse(entry.value.toString());
              if (timestamp != null &&
                  nowMillis - timestamp >= 0 &&
                  nowMillis - timestamp <
                      _notificationDedupWindow.inMilliseconds) {
                recentEvents[entry.key.toString()] = timestamp;
              }
            }
          }
        } catch (_) {}
      }

      final lastEventAt = recentEvents[eventKey];
      if (lastEventAt != null) {
        if (stableId.isNotEmpty && !shownIds.contains(stableId)) {
          shownIds.add(stableId);
          final boundedIds = shownIds.length > _maxStoredNotificationIds
              ? shownIds.sublist(shownIds.length - _maxStoredNotificationIds)
              : shownIds;
          await prefs.setStringList(_shownNotificationIdsKey, boundedIds);
        }
        await prefs.setString(
            _recentNotificationEventsKey, jsonEncode(recentEvents));
        debugPrint(
            '[PushNotificationService] Repeated notification event suppressed: $eventKey');
        return true;
      }

      recentEvents[eventKey] = nowMillis;
      final androidDetails = AndroidNotificationDetails(
        _channelForType(type),
        _channelNameForType(type),
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@drawable/ic_notification',
        color: Color(0xFF18C964),
        groupKey: 'kirux_${_categoryForType(type)}',
        setAsGroupSummary: false,
        visibility: NotificationVisibility.private,
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      );
      await _local.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
        ),
        payload: finalPayload,
      );

      if (stableId.isNotEmpty) shownIds.add(stableId);
      final boundedIds = shownIds.length > _maxStoredNotificationIds
          ? shownIds.sublist(shownIds.length - _maxStoredNotificationIds)
          : shownIds;
      await prefs.setStringList(_shownNotificationIdsKey, boundedIds);
      await prefs.setString(
          _recentNotificationEventsKey, jsonEncode(recentEvents));

      debugPrint(
          '[PushNotificationService] Local notification displayed successfully: id=$id, title=$title');
      return true;
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error showing local notification: $e\n$stack');
      return false;
    } finally {
      if (displayLockId != null) {
        _notificationDisplayInFlight.remove(displayLockId);
      }
    }
  }

  static void listenForRealtimeNotifications(String userId) {
    debugPrint(
        '[PushNotificationService] Realtime moved to FCM — polling active in NotificationsScreen.');
  }

  static void _handleNotificationNav(String type, Map<String, dynamic> data) {
    final ctx = _navigatorKey.currentContext;
    if (ctx == null) {
      debugPrint(
          '[PushNotificationService] Navigator context not ready. Storing pending navigation for type=$type');
      _pendingNotificationData = data;
      return;
    }

    debugPrint('[PushNotificationService] Executing navigation for type=$type');
    final root = Navigator.of(ctx, rootNavigator: true);

    try {
      switch (type) {
        case 'like':
        case 'comment':
        case 'reply':
        case 'mention':
        case 'mention_comment':
        case 'repost':
        case 'new_post':
        case 'post':
          final postId = data['post_id']?.toString();
          final actorId = data['actor_id']?.toString();
          if (postId != null && postId.isNotEmpty) {
            showModalBottomSheet(
              context: ctx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => CommentsSheet(postId: postId),
            );
          } else if (actorId != null && actorId.isNotEmpty) {
            root.push(MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: actorId)));
          }
          break;

        case 'follow':
          final actorId = data['actor_id']?.toString();
          if (actorId != null && actorId.isNotEmpty) {
            root.push(MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: actorId)));
          }
          break;

        case 'dm':
        case 'message':
        case 'dm_accepted':
          final chatId = data['chat_id']?.toString() ??
              data['conversation_id']?.toString();
          final otherUserId = data['sender_id']?.toString() ??
              data['actor_id']?.toString() ??
              '';
          final otherUsername = data['other_username']?.toString() ??
              data['actor_username']?.toString() ??
              'Chat';
          final otherAvatarUrl = data['other_avatar_url']?.toString() ??
              data['actor_avatar_url']?.toString() ??
              '';

          if (chatId != null && chatId.isNotEmpty) {
            final conversation = ConversationModel(
              id: chatId,
              otherUserId: otherUserId,
              otherUsername: otherUsername,
              otherAvatarUrl: otherAvatarUrl,
              lastMessage: data['body']?.toString() ?? '',
              status: 'active',
              updatedAt: DateTime.now(),
            );
            root.push(MaterialPageRoute(
                builder: (_) => ChatScreen(conversation: conversation)));
          } else {
            root.push(MaterialPageRoute(builder: (_) => const DmsScreen()));
          }
          break;

        case 'app_update':
        case 'update_progress':
        case 'silent_update':
          UpdateService.showVersionBottomSheet(ctx);
          break;

        case 'update':
          final postId = data['post_id']?.toString();
          if (postId != null && postId.isNotEmpty) {
            showModalBottomSheet(
              context: ctx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => CommentsSheet(postId: postId),
            );
          } else {
            UpdateService.showVersionBottomSheet(ctx);
          }
          break;

        case 'maintenance':
          final msg = data['message']?.toString() ??
              data['body']?.toString() ??
              'Kirux está en mantenimiento.';
          root.push(MaterialPageRoute(
              builder: (_) => MaintenanceScreen(message: msg)));
          break;

        case 'announcement':
        case 'broadcast':
        case 'system':
          final title =
              data['title']?.toString() ?? '📢 Comunicado Oficial de Kirux';
          final msg = data['body']?.toString() ??
              data['content']?.toString() ??
              'Novedades importantes en Kirux.';
          showDialog(
            context: ctx,
            builder: (dialogCtx) => AlertDialog(
              backgroundColor: const Color(0xFF131722),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFF2A2E3D)),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.campaign_rounded,
                        color: Color(0xFF00C853), size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                ],
              ),
              content: Text(
                msg,
                style: const TextStyle(
                    fontSize: 14, color: Color(0xFFB0B3B8), height: 1.45),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Entendido',
                      style: TextStyle(
                          color: Color(0xFF00C853),
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
          break;

        case 'achievement':
          final title = data['title']?.toString() ?? '🏆 ¡Nuevo Logro!';
          final msg = data['body']?.toString() ??
              data['content']?.toString() ??
              '¡Has alcanzado un nuevo hito en Kirux!';
          showDialog(
            context: ctx,
            builder: (dialogCtx) => AlertDialog(
              backgroundColor: const Color(0xFF131722),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFFFFB300)),
              ),
              title: Row(
                children: [
                  const Icon(Icons.emoji_events_rounded,
                      color: Color(0xFFFFB300), size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ),
                ],
              ),
              content: Text(msg,
                  style: const TextStyle(
                      fontSize: 14, color: Color(0xFFB0B3B8), height: 1.45)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('¡Genial!',
                      style: TextStyle(
                          color: Color(0xFFFFB300),
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
          break;

        default:
          final postId = data['post_id']?.toString();
          final actorId = data['actor_id']?.toString();
          if (postId != null && postId.isNotEmpty) {
            showModalBottomSheet(
              context: ctx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => CommentsSheet(postId: postId),
            );
          } else if (actorId != null && actorId.isNotEmpty) {
            root.push(MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: actorId)));
          }
          break;
      }
    } catch (e, stack) {
      debugPrint(
          '[PushNotificationService] Error executing navigation for type $type: $e\n$stack');
    }
  }

  static String titleForType(String type) {
    switch (type) {
      case 'like':
        return '❤️ Kirux — Nuevo like';
      case 'comment':
        return '💬 Kirux — Nuevo comentario';
      case 'reply':
        return '💬 Kirux — Nueva respuesta';
      case 'follow':
        return '👤 Kirux — Nuevo seguidor';
      case 'mention':
      case 'mention_comment':
        return '@ Kirux — Te mencionaron';
      case 'repost':
        return '🔁 Kirux — Nueva respuesta';
      case 'new_post':
      case 'post':
        return '✨ Kirux — Nueva publicación';
      case 'dm':
        return '💬 Kirux — Nuevo mensaje';
      case 'dm_accepted':
        return '✅ Kirux — Solicitud aceptada';
      case 'maintenance':
        return '🔧 Kirux — Mantenimiento';
      case 'update':
        return '🚀 Kirux — Nueva actualización';
      case 'announcement':
      case 'broadcast':
        return '📢 Kirux — Comunicado Oficial';
      case 'achievement':
        return '🏆 Kirux — ¡Nuevo Logro!';
      default:
        return 'Kirux';
    }
  }

  static String bodyForType(String type, Map<String, dynamic> data) {
    if (data['body'] != null && data['body'].toString().trim().isNotEmpty) {
      return data['body'].toString().trim();
    }
    if (data['content'] != null &&
        data['content'].toString().trim().isNotEmpty) {
      return data['content'].toString().trim();
    }
    final actor = data['actor_username']?.toString() ??
        data['username']?.toString() ??
        'Alguien';
    switch (type) {
      case 'like':
        return '$actor le dio like a tu post';
      case 'comment':
        return '$actor comentó tu post';
      case 'reply':
        return '$actor respondió a tu comentario';
      case 'follow':
        return '$actor comenzó a seguirte';
      case 'mention':
      case 'mention_comment':
        return '$actor te mencionó en una publicación';
      case 'repost':
        return '$actor respondió a tu publicación';
      case 'new_post':
      case 'post':
        return '$actor ha publicado un nuevo post';
      case 'dm':
        return '$actor te envió un mensaje';
      case 'dm_accepted':
        return 'Tu solicitud de DM fue aceptada';
      case 'maintenance':
        return data['message']?.toString() ??
            'Kirux entrará en mantenimiento pronto';
      case 'update':
        return '¡Hay una nueva actualización disponible de Kirux!';
      case 'announcement':
      case 'broadcast':
        return 'Hay un nuevo comunicado de la administración.';
      case 'achievement':
        return '¡Has desbloqueado un nuevo logro!';
      default:
        return 'Tienes una nueva notificación en Kirux';
    }
  }
}
