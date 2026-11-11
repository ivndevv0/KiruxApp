import 'dart:async';
import 'package:flutter/material.dart';

typedef RefreshCallback = Future<void> Function();

class AppRefreshService {
  static final AppRefreshService instance = AppRefreshService._();
  AppRefreshService._();

  static const Duration inactivityThreshold = Duration(seconds: 8);

  static const Duration minRefreshInterval = Duration(seconds: 3);

  Timer? _inactivityTimer;
  bool _isIdle = false;
  DateTime? _lastRefreshTime;
  DateTime? _pausedTime;
  bool _isRefreshing = false;

  final Map<String, RefreshCallback> _listeners = {};

  bool get isIdle => _isIdle;
  bool get isRefreshing => _isRefreshing;

  void registerListener(String key, RefreshCallback callback) {
    _listeners[key] = callback;
  }

  void unregisterListener(String key) {
    _listeners.remove(key);
  }

  void recordUserActivity() {
    if (_isIdle) {
      _isIdle = false;
      debugPrint('[AppRefreshService] Usuario volvió tras inactividad. Disparando auto-actualización...');
      triggerAutoRefresh(reason: 'inactivity_return', force: true);
    }

    _resetInactivityTimer();
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(inactivityThreshold, () {
      _isIdle = true;
      debugPrint('[AppRefreshService] App en reposo/inactiva (8s sin interacción).');
    });
  }

  void onAppPaused() {
    _pausedTime = DateTime.now();
    _inactivityTimer?.cancel();
    debugPrint('[AppRefreshService] App pausada en background a las $_pausedTime');
  }

  void onAppResumed() {
    final now = DateTime.now();
    final pausedAt = _pausedTime;
    _pausedTime = null;

    if (pausedAt != null) {
      final elapsed = now.difference(pausedAt);
      debugPrint('[AppRefreshService] App reanudada tras ${elapsed.inSeconds}s en background.');
      if (elapsed >= const Duration(seconds: 2)) {
        _isIdle = false;
        triggerAutoRefresh(reason: 'app_resumed', force: true);
      }
    } else {
      triggerAutoRefresh(reason: 'app_resumed_direct', force: true);
    }

    _resetInactivityTimer();
  }

  Future<void> triggerAutoRefresh({
    String reason = 'manual',
    bool force = false,
  }) async {
    if (_isRefreshing) return;

    final now = DateTime.now();
    if (!force && _lastRefreshTime != null) {
      final diff = now.difference(_lastRefreshTime!);
      if (diff < minRefreshInterval) {
        debugPrint('[AppRefreshService] Omitiendo refresco ($reason): cooldown activo (${diff.inSeconds}s < ${minRefreshInterval.inSeconds}s).');
        return;
      }
    }

    final focus = FocusManager.instance.primaryFocus;
    final isTyping = focus != null && focus.hasFocus;
    if (isTyping && !force) {
      debugPrint('[AppRefreshService] Usuario escribiendo en teclado, aplazando actualización para no interrumpir.');
      return;
    }

    _isRefreshing = true;
    _lastRefreshTime = now;
    debugPrint('[AppRefreshService] Ejecutando sincronización global (motivo: $reason)...');

    try {
      final callbacks = List<RefreshCallback>.from(_listeners.values);
      await Future.wait(
        callbacks.map((cb) async {
          try {
            await cb();
          } catch (e) {
            debugPrint('[AppRefreshService] Error en callback de refresco: $e');
          }
        }),
      );
      debugPrint('[AppRefreshService] Sincronización global completada con éxito.');
    } finally {
      _isRefreshing = false;
    }
  }

  void dispose() {
    _inactivityTimer?.cancel();
    _listeners.clear();
  }
}
