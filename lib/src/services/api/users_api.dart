import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/user/user_model.dart';
import '../../models/post/post_model.dart';
import '../../models/badges/badge_model.dart';
import '../auth/auth_service.dart';
import 'api_client.dart';

/// API de Usuarios: perfiles, follows, búsqueda, badges y actividad.
class UsersApi {
  static String get _base => ApiClient.baseUrl;
  static Future<Map<String, String>> _authHeaders({bool json = true}) =>
      ApiClient.authHeaders(json: json);
  static String _fixAvatar(String? url) => ApiClient.fixMediaUrl(url);
  static void _checkUnauthorized(http.Response resp) =>
      ApiClient.checkUnauthorized(resp);
  static Future<String?> get _uid => ApiClient.currentUserId;

  static const String _profileCachePrefix = 'kirux_cached_prof_';

  // ─── Perfiles ─────────────────────────────────────────────────────────────

  static Future<UserModel> getProfile(String profileId,
      {String? viewerId}) async {
    final cleanId = profileId.trim().replaceAll('@', '');
    if (cleanId.isEmpty) throw Exception('ID de perfil inválido o vacío');
    final isUuid = RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(cleanId);
    if (!isUuid) {
      final byUser = await getProfileByUsername(cleanId);
      if (byUser != null) return byUser;
    }
    try {
      final vId = viewerId ?? await AuthService.getCurrentUserId();
      final headers = await _authHeaders();
      final uri = Uri.parse(
          '$_base/api/profiles/$cleanId${vId != null ? '?viewerId=$vId' : ''}');
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        final byUser = await getProfileByUsername(cleanId);
        if (byUser != null) return byUser;
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString('$_profileCachePrefix$cleanId');
        if (cached != null && cached.isNotEmpty) {
          return UserModel.fromJson(
              Map<String, dynamic>.from(jsonDecode(cached) as Map));
        }
        throw Exception('Profile not found (${resp.statusCode})');
      }
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url']?.toString());
      m['counts'] ??= {
        'posts': m['postsCount'] ?? 0,
        'followers': m['followersCount'] ?? 0,
        'following': m['followingCount'] ?? 0
      };
      m['isFollowing'] = m['isFollowing'] ?? false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('$_profileCachePrefix$cleanId', jsonEncode(m));
        if (m['username'] != null) {
          await prefs.setString(
              '$_profileCachePrefix${m['username'].toString().toLowerCase()}',
              jsonEncode(m));
        }
      } catch (_) {}
      return UserModel.fromJson(m);
    } catch (e) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString('$_profileCachePrefix$cleanId') ??
            prefs.getString('$_profileCachePrefix${cleanId.toLowerCase()}');
        if (cached != null && cached.isNotEmpty) {
          return UserModel.fromJson(
              Map<String, dynamic>.from(jsonDecode(cached) as Map));
        }
      } catch (_) {}
      rethrow;
    }
  }

  static Future<UserModel?> getProfileByUsername(String username) async {
    final clean = username.trim().replaceAll('@', '');
    if (clean.isEmpty) return null;
    try {
      final vId = await AuthService.getCurrentUserId();
      final headers = await _authHeaders();
      final uri = Uri.parse(
          '$_base/api/profiles/by-username/$clean${vId != null ? '?viewerId=$vId' : ''}');
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        final isUuid = RegExp(
                r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(clean);
        if (isUuid) {
          final resp2 = await http
              .get(
                  Uri.parse(
                      '$_base/api/profiles/$clean${vId != null ? '?viewerId=$vId' : ''}'),
                  headers: headers)
              .timeout(const Duration(seconds: 10));
          if (resp2.statusCode == 200) {
            final m2 = Map<String, dynamic>.from(jsonDecode(resp2.body) as Map);
            m2['avatar_url'] = _fixAvatar(m2['avatar_url']?.toString());
            m2['counts'] ??= {
              'posts': m2['postsCount'] ?? 0,
              'followers': m2['followersCount'] ?? 0,
              'following': m2['followingCount'] ?? 0
            };
            m2['isFollowing'] = m2['isFollowing'] ?? false;
            try {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString(
                  '$_profileCachePrefix${clean.toLowerCase()}', jsonEncode(m2));
            } catch (_) {}
            return UserModel.fromJson(m2);
          }
        }
        try {
          final prefs = await SharedPreferences.getInstance();
          final cached =
              prefs.getString('$_profileCachePrefix${clean.toLowerCase()}');
          if (cached != null && cached.isNotEmpty) {
            return UserModel.fromJson(
                Map<String, dynamic>.from(jsonDecode(cached) as Map));
          }
        } catch (_) {}
        return null;
      }
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url']?.toString());
      m['counts'] ??= {
        'posts': m['postsCount'] ?? 0,
        'followers': m['followersCount'] ?? 0,
        'following': m['followingCount'] ?? 0
      };
      m['isFollowing'] = m['isFollowing'] ?? false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
            '$_profileCachePrefix${clean.toLowerCase()}', jsonEncode(m));
        if (m['id'] != null) {
          await prefs.setString(
              '$_profileCachePrefix${m['id']}', jsonEncode(m));
        }
      } catch (_) {}
      return UserModel.fromJson(m);
    } catch (e) {
      debugPrint('getProfileByUsername error: $e');
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached =
            prefs.getString('$_profileCachePrefix${clean.toLowerCase()}');
        if (cached != null && cached.isNotEmpty) {
          return UserModel.fromJson(
              Map<String, dynamic>.from(jsonDecode(cached) as Map));
        }
      } catch (_) {}
      return null;
    }
  }

  static Future<void> invalidateProfileCache(String identifier) async {
    try {
      final clean = identifier.trim().replaceAll('@', '').toLowerCase();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_profileCachePrefix$clean');
      await prefs.remove('$_profileCachePrefix$identifier');
    } catch (_) {}
  }

  // ─── Follows ──────────────────────────────────────────────────────────────

  static Future<List<UserModel>> getFollowers(String profileId) async {
    try {
      final uid = await _uid;
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/profiles/$profileId/followers').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : ((decoded as Map<String, dynamic>)['profiles'] as List? ?? []);
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] =
            m['counts'] ?? {'posts': 0, 'followers': 0, 'following': 0};
        m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        return UserModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getFollowers error: $e');
      return [];
    }
  }

  static Future<List<UserModel>> getFollowing(String profileId) async {
    try {
      final uid = await _uid;
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/profiles/$profileId/following').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : ((decoded as Map<String, dynamic>)['profiles'] as List? ?? []);
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] =
            m['counts'] ?? {'posts': 0, 'followers': 0, 'following': 0};
        if (uid != null && uid == profileId) {
          m['isFollowing'] = true;
        } else {
          m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        }
        return UserModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getFollowing error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getUserCommunities(
      String profileId) async {
    try {
      final uid = await _uid;
      final headers = await _authHeaders(json: false);
      final uri =
          Uri.parse('$_base/api/profiles/$profileId/communities').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List list = (decoded is Map<String, dynamic>)
          ? (decoded['communities'] as List? ?? [])
          : [];
      return list
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (e) {
      debugPrint('getUserCommunities error: $e');
      return [];
    }
  }

  static Future<void> toggleFollow(String followingId) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/follows'),
          headers: headers,
          body: jsonEncode({'followingId': followingId}),
        )
        .timeout(const Duration(seconds: 10));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_profileCachePrefix$followingId');
    } catch (_) {}
  }

  // ─── Posts del usuario ────────────────────────────────────────────────────

  static Future<List<PostModel>> getUserPosts(String userId,
      {String? viewerId}) async {
    try {
      final uid = viewerId ?? await _uid;
      String effectiveTarget = userId.trim().replaceAll('@', '');
      final isUuid = RegExp(
              r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
          .hasMatch(effectiveTarget);
      if (!isUuid && effectiveTarget.isNotEmpty) {
        final prof = await getProfileByUsername(effectiveTarget);
        if (prof != null) effectiveTarget = prof.id;
      }
      final uri = Uri.parse('$_base/api/posts/user/$effectiveTarget').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List;
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = m['profiles'] as Map<String, dynamic>;
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getUserPosts error: $e');
      return [];
    }
  }

  // ─── Actualización de perfil ──────────────────────────────────────────────

  static Future<void> updateProfile({
    required String fullName,
    required String username,
    String? email,
    String? phone,
    String? bio,
    String? website,
    String? avatarUrl,
    String? avatarRingColor,
    String? bannerUrl,
    bool? accountPrivate,
    bool? showOnline,
    bool? showBirthDate,
    bool? allowTagging,
    String? dmPrivacy,
  }) async {
    final headers = await _authHeaders();
    final body = <String, dynamic>{
      'fullName': fullName,
      'username': username,
      if (email != null) 'email': email.trim().toLowerCase(),
      if (phone != null) 'phone': phone.trim(),
      if (bio != null) 'bio': bio,
      if (website != null) 'website': website.trim(),
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (avatarRingColor != null) 'avatarRingColor': avatarRingColor,
      if (bannerUrl != null) 'bannerUrl': bannerUrl,
      if (accountPrivate != null) 'accountPrivate': accountPrivate,
      if (showOnline != null) 'showOnline': showOnline,
      if (showBirthDate != null) 'showBirthDate': showBirthDate,
      if (allowTagging != null) 'allowTagging': allowTagging,
      if (dmPrivacy != null) 'dmPrivacy': dmPrivacy,
    };
    final resp = await http
        .post(
          Uri.parse('$_base/api/profiles/update'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al actualizar perfil');
    }
  }

  static Future<Map<String, dynamic>> requestEmailChange(
      String newEmail) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/profiles/request-email-change'),
          headers: headers,
          body: jsonEncode({'newEmail': newEmail.trim().toLowerCase()}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(resp.body) as Map<String, dynamic>? ?? {};
    if (resp.statusCode == 200) {
      return {'success': true, 'message': data['message'] ?? 'Código enviado'};
    } else {
      return {
        'success': false,
        'error': data['error'] ?? 'Error al enviar código'
      };
    }
  }

  static Future<Map<String, dynamic>> confirmEmailChange(
      String newEmail, String code) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/profiles/confirm-email-change'),
          headers: headers,
          body: jsonEncode(
              {'newEmail': newEmail.trim().toLowerCase(), 'code': code.trim()}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(resp.body) as Map<String, dynamic>? ?? {};
    if (resp.statusCode == 200) {
      return {'success': true, 'email': data['email'] ?? newEmail};
    } else {
      return {
        'success': false,
        'error': data['error'] ?? 'Código incorrecto o expirado'
      };
    }
  }

  static Future<void> updateUserSettings(Map<String, dynamic> settings) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/profiles/update'),
          headers: headers,
          body: jsonEncode(settings),
        )
        .timeout(const Duration(seconds: 10));
  }

  // ─── Búsqueda de usuarios ─────────────────────────────────────────────────

  static Future<List<UserModel>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final clean = query.trim().replaceAll('@', '');
      final uid = await _uid ?? '';
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/search').replace(queryParameters: {
        'q': clean,
        if (uid.isNotEmpty) 'userId': uid,
      });
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final users = (data['profiles'] ?? data['users'] ?? []) as List;
      return users.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] = {'posts': 0, 'followers': 0, 'following': 0};
        m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        return UserModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('searchUsers error: $e');
      return [];
    }
  }

  static Future<List<UserModel>> getSuggestedUsers() async {
    try {
      final uid = await _uid ?? '';
      final params = <String, String>{if (uid.isNotEmpty) 'userId': uid};
      final uri = Uri.parse('$_base/api/suggested-users')
          .replace(queryParameters: params.isNotEmpty ? params : null);
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List? ?? [];
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] = {
          'posts': 0,
          'followers': m['followersCount'] ?? 0,
          'following': 0
        };
        return UserModel.fromJson(m);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ─── Badges ───────────────────────────────────────────────────────────────

  static Future<List<BadgeModel>> getUserBadges(String userId) async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/badges/user/$userId'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List? ?? [];
      return data
          .map((j) => BadgeModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<BadgeModel>> getAllBadges() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/badges'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List? ?? [];
      return data
          .map((j) => BadgeModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<BadgeModel>> getAvailableBadges() => getAllBadges();

  static Future<List<String>> getUserBadgeIds(String userId) async {
    final badges = await getUserBadges(userId);
    return badges.map((b) => b.id).toList();
  }

  static Future<void> grantBadge(String userId, String badgeId) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/admin/users/$userId/action'),
          headers: headers,
          body: jsonEncode({'action': 'grant_badge', 'badgeId': badgeId}),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<void> revokeBadge(String userId, String badgeId) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/admin/users/$userId/action'),
          headers: headers,
          body: jsonEncode({'action': 'revoke_badge', 'badgeId': badgeId}),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<BadgeModel?> createBadge({
    required String name,
    required String description,
    required String iconUrl,
    required String rarity,
  }) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/stickers/admin/badges'),
            headers: headers,
            body: jsonEncode({
              'name': name,
              'description': description,
              'icon_url': iconUrl,
              'rarity': rarity,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        return BadgeModel.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (e) {
      debugPrint('createBadge error: $e');
    }
    return null;
  }

  static Future<bool> equipBadge(String? badgeId) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/stickers/badges/equip'),
            headers: headers,
            body: jsonEncode({'badgeId': badgeId}),
          )
          .timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ─── Actividad / Racha ────────────────────────────────────────────────────

  static Future<Map<String, dynamic>?> sendActivityHeartbeat(
      {int activeSeconds = 30}) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/users/activity-heartbeat'),
            headers: headers,
            body: jsonEncode({'active_seconds': activeSeconds}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getActivityStreak() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .get(
            Uri.parse('$_base/api/users/activity-streak'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      final uid = await _uid;
      if (uid != null && uid.isNotEmpty) {
        final profResp = await http
            .get(Uri.parse('$_base/api/profiles/$uid'), headers: headers)
            .timeout(const Duration(seconds: 8));
        if (profResp.statusCode == 200) {
          final prof = jsonDecode(profResp.body) as Map<String, dynamic>;
          final streak = (prof['activity_streak'] as num?)?.toInt() ?? 0;
          final todaySec =
              (prof['activity_today_seconds'] as num?)?.toInt() ?? 0;
          final lastCompletedStr =
              prof['activity_last_completed_at']?.toString();
          double hoursRem = 42.0;
          if (lastCompletedStr != null && lastCompletedStr.isNotEmpty) {
            final lastDate = DateTime.tryParse(lastCompletedStr);
            if (lastDate != null) {
              final elapsed =
                  DateTime.now().difference(lastDate).inMinutes / 60.0;
              hoursRem = (42.0 - elapsed).clamp(0.0, 42.0);
            }
          }
          return {
            'activity_streak': streak,
            'today_seconds': todaySec,
            'goal_seconds': 600,
            'is_completed_today': todaySec >= 600,
            'hours_remaining_42h': hoursRem,
          };
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Solicita al servidor la exportación de todos los datos del usuario
  /// según el RGPD. Devuelve la URL de descarga o los datos en bruto.
  static Future<Map<String, dynamic>?> exportUserData() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/users/export-data'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      // Algunos servidores responden con la URL directamente en el body
      if (resp.statusCode == 202) {
        return {
          'status': 'processing',
          'message':
              'Tu exportación está en proceso. Recibirás un email cuando esté lista.'
        };
      }
      return null;
    } catch (e) {
      debugPrint('exportUserData error: $e');
      return null;
    }
  }
}
