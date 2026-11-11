import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_service.dart';
import '../auth/auth_service.dart';
import '../auth/secure_storage_service.dart';
import 'pending_post.dart';
export 'pending_post.dart';

// Compatibility name: queues complete publications for network replay.
class BluetoothOfflineSyncService {
  static final instance = BluetoothOfflineSyncService._();
  BluetoothOfflineSyncService._() {
    _ready = _init();
  }
  static const _storageKey = 'kirux_offline_posts_v2';
  static const _maxQueueLength = 100;
  static const _maxQueueAge = Duration(days: 14);
  final List<PendingPost> _queue = [];
  late final Future<void> _ready;
  Timer? _syncTimer;
  bool _isFlushing = false;
  List<PendingPost> get queue => List.unmodifiable(_queue);
  int get pendingCount => _queue.length;
  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    // Old items have neither an author nor complete visibility settings.
    await prefs.remove('kirux_offline_sync_queue_v1');
    var raw = await SecureStorageService.readProtectedValue(_storageKey);
    if (raw == null) {
      // Migrate legacy plain preferences into Android Keystore/Keychain storage.
      raw = prefs.getString(_storageKey);
    }
    if (raw != null) {
      try {
        final cutoff = DateTime.now().subtract(_maxQueueAge);
        _queue.addAll((jsonDecode(raw) as List)
            .map((e) =>
                PendingPost.fromJson(Map<String, dynamic>.from(e as Map)))
            .where((post) => post.createdAt.isAfter(cutoff))
            .take(_maxQueueLength));
      } catch (e) {
        debugPrint('Invalid offline queue: $e');
      }
    }
    await prefs.remove(_storageKey);
    await _persistQueue();
    _syncTimer = Timer.periodic(
        const Duration(seconds: 20), (_) => unawaited(flushQueue()));
  }

  Future<void> _persistQueue() async {
    await SecureStorageService.writeProtectedValue(
        _storageKey, jsonEncode(_queue.map((p) => p.toJson()).toList()));
  }

  Future<bool> enqueueAndTryBluetooth(
      {required String type,
      required Map<String, dynamic> payload,
      required String target,
      required String authorId,
      required String requestId,
      BuildContext? context}) async {
    await _ready;
    if (type != 'post' || authorId != await AuthService.getCurrentUserId()) {
      return false;
    }
    if (!_queue
        .any((p) => p.requestId == requestId && p.authorId == authorId)) {
      if (_queue.length >= _maxQueueLength) {
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'La cola sin conexión está llena. Publica cuando vuelva la conexión.'),
          ));
        }
        return false;
      }
      _queue.add(PendingPost(
          authorId: authorId, requestId: requestId, payload: payload));
      await _persistQueue();
    }
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Publicación guardada. Se enviará al recuperar la conexión con esta cuenta.')));
    }
    return true;
  }

  Future<void> flushQueue() async {
    await _ready;
    if (_isFlushing) return;
    _isFlushing = true;
    try {
      final cutoff = DateTime.now().subtract(_maxQueueAge);
      final expiredCount = _queue.length;
      _queue.removeWhere((post) => post.createdAt.isBefore(cutoff));
      if (_queue.length != expiredCount) await _persistQueue();
      for (final post in List<PendingPost>.from(_queue)) {
        if (post.authorId != await AuthService.getCurrentUserId()) continue;
        if (post.retryAfter != null &&
            post.retryAfter!.isAfter(DateTime.now())) {
          continue;
        }
        final p = post.payload;
        try {
          await ApiService.createPost(
              content: p['content'] as String? ?? '',
              imageUrls: (p['imageUrls'] as List?)?.cast<String>(),
              isAnonymous: p['isAnonymous'] == true,
              isUpdate: p['isUpdate'] == true,
              videoUrl: p['videoUrl'] as String?,
              pollQuestion: p['pollQuestion'] as String?,
              pollOptions: (p['pollOptions'] as List?)?.cast<String>(),
              communityId: p['communityId'] as String?,
              showInFeed: p['showInFeed'] != false,
              clientRequestId: post.requestId,
              expectedAuthorId: post.authorId);
          _queue.removeWhere((q) =>
              q.authorId == post.authorId && q.requestId == post.requestId);
          await _persistQueue();
        } catch (e) {
          debugPrint('Offline post remains pending: $e');
          final index = _queue.indexWhere((item) =>
              item.authorId == post.authorId &&
              item.requestId == post.requestId);
          if (index >= 0) {
            final attempts = post.attempts + 1;
            final delaySeconds = math
                .min(
                  6 * 60 * 60,
                  20 * math.pow(2, math.min(attempts - 1, 10)).toInt(),
                )
                .toInt();
            _queue[index] = post.copyWith(
              attempts: attempts,
              retryAfter: DateTime.now().add(Duration(seconds: delaySeconds)),
            );
            await _persistQueue();
          }
        }
      }
    } finally {
      _isFlushing = false;
    }
  }

  void dispose() {
    _syncTimer?.cancel();
  }
}
