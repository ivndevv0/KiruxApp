import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_service.dart';
import '../auth/auth_service.dart';

class ActivityStreakService with WidgetsBindingObserver {
  static final ActivityStreakService instance = ActivityStreakService._();
  ActivityStreakService._();

  static const String _keyStreak = 'kirux_activity_streak_count';
  static const String _keyTodaySeconds = 'kirux_activity_today_seconds';
  static const String _keyTodayDate = 'kirux_activity_today_date';
  static const String _keyLastCompleted = 'kirux_activity_last_completed';

  final ValueNotifier<int> streak = ValueNotifier<int>(0);
  final ValueNotifier<int> todaySeconds = ValueNotifier<int>(0);
  final ValueNotifier<bool> isCompletedToday = ValueNotifier<bool>(false);
  final ValueNotifier<double> hoursRemaining42h = ValueNotifier<double>(42.0);

  Timer? _ticker;
  int _pendingSeconds = 0;
  bool _isForeground = true;
  bool _initialized = false;

  void init() {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);
    _loadLocal();
    _startTracking();
    syncWithServer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = (state == AppLifecycleState.resumed);
    if (!_isForeground && _pendingSeconds > 0) {
      _flushPendingHeartbeat();
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final savedDate = prefs.getString(_keyTodayDate);

      streak.value = prefs.getInt(_keyStreak) ?? 0;
      if (streak.value <= 0) {
        final authUser = AuthService.instance?.user;
        if (authUser != null && authUser['activity_streak'] != null) {
          streak.value = (authUser['activity_streak'] as num).toInt();
        }
      }
      if (savedDate == todayStr) {
        todaySeconds.value = prefs.getInt(_keyTodaySeconds) ?? 0;
      } else {
        todaySeconds.value = 0;
      }
      isCompletedToday.value = todaySeconds.value >= 600;

      final lastComp = prefs.getString(_keyLastCompleted);
      if (lastComp != null) {
        final lastDt = DateTime.tryParse(lastComp);
        if (lastDt != null) {
          final diff = DateTime.now().difference(lastDt).inSeconds / 3600.0;
          if (diff > 42 && streak.value > 0) {
            streak.value = 0;
          }
          hoursRemaining42h.value = (42.0 - diff).clamp(0.0, 42.0);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      await prefs.setInt(_keyStreak, streak.value);
      await prefs.setInt(_keyTodaySeconds, todaySeconds.value);
      await prefs.setString(_keyTodayDate, todayStr);
      if (isCompletedToday.value) {
        await prefs.setString(_keyLastCompleted, DateTime.now().toIso8601String());
      }
    } catch (_) {}
  }

  void _startTracking() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isForeground) return;

      todaySeconds.value++;
      _pendingSeconds++;

      if (todaySeconds.value >= 600 && !isCompletedToday.value) {
        isCompletedToday.value = true;
        streak.value++;
        _saveLocal();
      }

      // Cada 30 segundos acumulados en primer plano, sincronizar
      if (_pendingSeconds >= 30) {
        _flushPendingHeartbeat();
      }
    });
  }

  Future<void> _flushPendingHeartbeat() async {
    final toSend = _pendingSeconds;
    _pendingSeconds = 0;
    if (toSend <= 0) return;

    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      _saveLocal();
      return;
    }

    try {
      final res = await ApiService.sendActivityHeartbeat(activeSeconds: toSend);
      if (res != null) {
        if (res['activity_streak'] != null) {
          streak.value = res['activity_streak'] as int;
        }
        if (res['today_seconds'] != null) {
          todaySeconds.value = res['today_seconds'] as int;
        }
        if (res['is_completed_today'] != null) {
          isCompletedToday.value = res['is_completed_today'] as bool;
        }
        if (res['hours_remaining_42h'] != null) {
          hoursRemaining42h.value = (res['hours_remaining_42h'] as num).toDouble();
        }
        _saveLocal();
      }
    } catch (_) {
      _pendingSeconds = (_pendingSeconds + toSend).clamp(0, 600);
      _saveLocal();
    }
  }

  Future<void> syncWithServer() async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) return;

    try {
      final res = await ApiService.getActivityStreak();
      if (res != null) {
        if (res['activity_streak'] != null) {
          streak.value = (res['activity_streak'] as num).toInt();
        }
        if (res['today_seconds'] != null) {
          todaySeconds.value = (res['today_seconds'] as num).toInt();
        }
        if (res['is_completed_today'] != null) {
          isCompletedToday.value = res['is_completed_today'] as bool;
        }
        if (res['hours_remaining_42h'] != null) {
          hoursRemaining42h.value = (res['hours_remaining_42h'] as num).toDouble();
        }
        _saveLocal();
      } else {
        final authUser = AuthService.instance?.user;
        if (authUser != null && authUser['activity_streak'] != null) {
          final s = (authUser['activity_streak'] as num).toInt();
          if (s > 0) {
            streak.value = s;
            _saveLocal();
          }
        }
      }
    } catch (_) {}
  }

  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
