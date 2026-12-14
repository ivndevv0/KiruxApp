import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/community/community_model.dart';
import '../../models/post/post_model.dart';
import 'api_client.dart';

class CommunitiesApi {
  static Future<String> _key(String base) async =>
      '${base}_v4_${await ApiClient.currentUserId ?? 'guest'}';
  static const String _prefCommunitiesCacheKey = 'kirux_cached_communities_v3';
  static const String _prefCommunityPostsPrefix = 'kirux_cached_comm_posts_v3_';
  static const String _prefJoinedCommunitiesKey = 'kirux_joined_communities_v3';

  static Future<void> clearAllLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('kirux_cached_communities_v3');
      await prefs.remove('kirux_cached_communities_v2');
      await prefs.remove('kirux_cached_communities_');
      await prefs.remove('kirux_joined_communities_v2');
      await prefs.remove('kirux_joined_communities_v3');
      final keys = prefs.getKeys();
      for (final k in keys) {
        if (k.startsWith('kirux_cached_comm') ||
            k.startsWith('kirux_joined_comm')) {
          await prefs.remove(k);
        }
      }
    } catch (_) {}
  }

  static bool _isMockCommunity(CommunityModel c) {
    final id = c.id.toLowerCase();
    final slug = c.slug.toLowerCase();
    if (id.startsWith('b0000000-') || id.startsWith('b0000')) return true;
    if (['tecnologia', 'gaming', 'arte', 'musica', 'memes', 'anime']
            .contains(slug) &&
        id.startsWith('b0000')) {
      return true;
    }
    return false;
  }

  static Future<Set<String>> _getJoinedCommunityIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(await _key(_prefJoinedCommunitiesKey));
      final set = list
              ?.where((id) => !id.toLowerCase().startsWith('b0000000-'))
              .toSet() ??
          <String>{};
      return set;
    } catch (_) {
      return <String>{};
    }
  }

  static Future<void> _setJoinedCommunityId(String id, bool joined) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final set =
          (prefs.getStringList(await _key(_prefJoinedCommunitiesKey)) ?? [])
              .toSet();
      if (joined) {
        set.add(id);
      } else {
        set.remove(id);
      }
      await prefs.setStringList(
          await _key(_prefJoinedCommunitiesKey), set.toList());
    } catch (_) {}
  }

  static Future<List<CommunityModel>> getCachedCommunities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(await _key(_prefCommunitiesCacheKey));
      if (cached != null) {
        final decoded = jsonDecode(cached);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((j) => CommunityModel.fromJson(Map<String, dynamic>.from(j)))
              .where((c) => !_isMockCommunity(c))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _saveCommunitiesToCache(List<CommunityModel> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final filtered = list.where((c) => !_isMockCommunity(c)).toList();
      final encoded = jsonEncode(filtered.map((c) => c.toJson()).toList());
      await prefs.setString(await _key(_prefCommunitiesCacheKey), encoded);
    } catch (_) {}
  }

  static Future<void> _invalidateCommunityListCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(await _key(_prefCommunitiesCacheKey));
    } catch (_) {}
  }

  static Future<void> saveCommunityPostsToCache(
      String communityId, List rawList) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          await _key('$_prefCommunityPostsPrefix$communityId'),
          jsonEncode(rawList));
    } catch (_) {}
  }

  static Future<List<PostModel>> getCachedCommunityPosts(
      String communityId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw =
          prefs.getString(await _key('$_prefCommunityPostsPrefix$communityId'));
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((j) => PostModel.fromJson(Map<String, dynamic>.from(j)))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  static Future<List<CommunityModel>> getCommunities({
    String? query,
    String? category,
    bool? mine,
    bool? created,
    String? sort,
    int limit = 40,
    int offset = 0,
  }) async {
    final myUid = await ApiClient.currentUserId;

    try {
      final headers = await ApiClient.authHeaders();
      final params = <String, String>{};
      if (myUid != null && myUid.isNotEmpty) {
        params['viewerId'] = myUid;
        params['userId'] = myUid;
        headers['x-user-id'] = myUid;
      }
      if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
      if (category != null &&
          category.isNotEmpty &&
          category != 'all' &&
          category != 'todas') {
        params['category'] = category;
      }
      if (mine == true) params['mine'] = 'true';
      if (created == true) params['created'] = 'true';
      if (sort != null && sort.isNotEmpty) params['sort'] = sort;
      if (limit > 0) params['limit'] = limit.toString();
      if (offset > 0) params['offset'] = offset.toString();

      final uri = Uri.parse('${ApiClient.baseUrl}/api/communities').replace(
        queryParameters: params.isNotEmpty ? params : null,
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final list =
            ((data is Map ? data['communities'] : data) as List?) ?? [];
        final fetchedList = list
            .whereType<Map>()
            .map((j) => CommunityModel.fromJson(Map<String, dynamic>.from(j)))
            .where((c) => !_isMockCommunity(c))
            .toList();

        final enriched = fetchedList;

        if (query == null &&
            category == null &&
            mine != true &&
            created != true) {
          unawaited(_saveCommunitiesToCache(enriched));
        }
        return enriched;
      }
    } catch (e) {
      debugPrint('getCommunities server error, falling back to cache: $e');
    }

    // Solo si el servidor no respondió por desconexión de red, usamos la caché local
    final cached = await getCachedCommunities();
    final joinedIds = await _getJoinedCommunityIds();

    final enriched = cached.where((c) => !_isMockCommunity(c)).map((c) {
      final isJoined = c.isMember ||
          joinedIds.contains(c.id) ||
          joinedIds.contains(c.slug) ||
          (myUid != null && c.creatorId == myUid);
      return c.copyWith(
        isMember: isJoined,
        isOwner: c.isOwner || (myUid != null && c.creatorId == myUid),
        userRole: c.userRole ??
            ((myUid != null && c.creatorId == myUid)
                ? 'owner'
                : (isJoined ? 'member' : null)),
      );
    }).toList();

    return enriched.where((c) {
      if (mine == true && !c.isMember) return false;
      if (created == true && !c.isOwner) return false;
      if (category != null &&
          category.isNotEmpty &&
          category != 'all' &&
          category != 'todas') {
        if (c.category.toLowerCase() != category.toLowerCase()) return false;
      }
      if (query != null && query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        final matchName = c.name.toLowerCase().contains(q);
        final matchSlug = c.slug.toLowerCase().contains(q);
        final matchDesc = c.description.toLowerCase().contains(q);
        if (!matchName && !matchSlug && !matchDesc) return false;
      }
      return true;
    }).toList();
  }

  static Future<CommunityModel?> getCommunity(String idOrSlug) async {
    final clean = idOrSlug.trim().replaceFirst(RegExp(r'^@'), '');
    final myUid = await ApiClient.currentUserId;

    try {
      final headers = await ApiClient.authHeaders();
      final uri =
          Uri.parse('${ApiClient.baseUrl}/api/communities/$clean').replace(
        queryParameters:
            myUid != null && myUid.isNotEmpty ? {'viewerId': myUid} : null,
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final rawCommunity = data is Map && data['community'] is Map
            ? data['community'] as Map
            : data is Map && data['id'] != null
                ? data
                : null;
        if (rawCommunity != null) {
          final model =
              CommunityModel.fromJson(Map<String, dynamic>.from(rawCommunity));
          await _setJoinedCommunityId(model.id, model.isMember);
          return model;
        }
      }
      if (resp.statusCode == 401 ||
          resp.statusCode == 403 ||
          resp.statusCode == 404) {
        return null;
      }
    } catch (e) {
      debugPrint('getCommunity error: $e');
    }

    // Respaldo en caché si no hay red
    final all = await getCachedCommunities();
    final lower = clean.toLowerCase();
    for (final c in all) {
      if (c.id.toLowerCase() == lower || c.slug.toLowerCase() == lower) {
        return c;
      }
    }
    return null;
  }

  static Future<CommunityModel?> createCommunity({
    required String name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
    String? rules,
    bool isPrivate = false,
  }) async {
    final myUid = await ApiClient.currentUserId;

    final headers = await ApiClient.authHeaders();
    if (myUid != null && myUid.isNotEmpty) {
      headers['x-user-id'] = myUid;
    }
    final body = {
      'name': name,
      'description': description,
      'category': category ?? 'general',
      'avatar_url': avatarUrl,
      'banner_url': bannerUrl,
      'rules': rules,
      'is_private': isPrivate,
      if (myUid != null && myUid.isNotEmpty) 'creatorId': myUid,
    };
    final resp = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/communities'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode == 201 || resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      final commMap = (data is Map && data['community'] is Map)
          ? (data['community'] as Map)
          : (data is Map ? data : null);
      if (commMap != null) {
        var model = CommunityModel.fromJson(Map<String, dynamic>.from(commMap));
        await clearAllLocalCache();
        await _setJoinedCommunityId(model.id, true);
        final fresh = await getCommunity(model.id);
        if (fresh != null) model = fresh;
        return model;
      }
    }
    final err = jsonDecode(resp.body) as Map?;
    throw Exception(
        err?['error'] ?? 'Error al crear comunidad (${resp.statusCode})');
  }

  static Future<Map<String, dynamic>> joinCommunity(String communityId) async {
    try {
      final headers = await ApiClient.authHeaders(json: true);
      final myUid = await ApiClient.currentUserId;
      if (myUid != null && myUid.isNotEmpty) {
        headers['x-user-id'] = myUid;
      }
      final resp = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/communities/$communityId/join'),
            headers: headers,
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10));

      ApiClient.checkUnauthorized(resp);

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic>) {
          final isMember = data['is_member'] == true || data['joined'] == true;
          await _setJoinedCommunityId(communityId, isMember);
          return {
            'success': true,
            'is_member': isMember,
            'joined': isMember,
            'role': data['role']?.toString() ?? (isMember ? 'member' : null),
            'members_count': (data['members_count'] as num?)?.toInt(),
            'message': data['message']?.toString() ??
                (isMember
                    ? '¡Te has unido con éxito!'
                    : 'Has salido de la comunidad.'),
          };
        }
      } else {
        final err = jsonDecode(resp.body) as Map?;
        return {
          'success': false,
          'error': err?['error']?.toString() ??
              'Error al unirse a la comunidad (${resp.statusCode})',
        };
      }
    } catch (e) {
      debugPrint('joinCommunity error: $e');
      return {
        'success': false,
        'error': 'Error de conexión. Inténtalo de nuevo.',
      };
    }

    return {
      'success': false,
      'error': 'No se pudo actualizar la membresía',
    };
  }

  static Future<Map<String, dynamic>> leaveCommunity(String idOrSlug) async {
    try {
      final headers = await ApiClient.authHeaders(json: true);
      final resp = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/communities/$idOrSlug/leave'),
            headers: headers,
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10));
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode == 200) {
        await _setJoinedCommunityId(idOrSlug, false);
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic>) {
          return {
            'success': true,
            'is_member': false,
            'joined': false,
            'members_count': (data['members_count'] as num?)?.toInt(),
            'message':
                data['message']?.toString() ?? 'Has salido de la comunidad.',
          };
        }
      }
    } catch (_) {}

    return {
      'success': false,
      'error': 'No se pudo salir de la comunidad. Inténtalo de nuevo.',
    };
  }

  static Future<List<PostModel>> getCommunityPosts(String communityId,
      {int limit = 20,
      int offset = 0,
      String? before,
      String? beforeId,
      bool newsOnly = false}) async {
    final owner = await ApiClient.currentUserId;
    try {
      final uri = Uri.parse(
        '${ApiClient.baseUrl}/api/communities/$communityId/posts',
      ).replace(queryParameters: {
        'limit': '$limit',
        if (newsOnly) 'type': 'news',
        if (before == null || before.isEmpty) 'offset': '$offset',
        if (before != null && before.isNotEmpty) 'before': before,
        if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
      });
      final resp = await ApiClient.authenticatedRequest((headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 10)));
      if (owner != await ApiClient.currentUserId) return [];
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final list = decoded is List
            ? decoded
            : ((decoded is Map ? decoded['posts'] as List? : null) ?? []);
        if (offset == 0 && !newsOnly) {
          await saveCommunityPostsToCache(communityId, list);
        }
        return list
            .whereType<Map>()
            .map((j) => PostModel.fromJson(Map<String, dynamic>.from(j)))
            .toList();
      }
      if ([401, 403, 404].contains(resp.statusCode)) {
        final prefs = await SharedPreferences.getInstance();
        await prefs
            .remove(await _key('$_prefCommunityPostsPrefix$communityId'));
        return [];
      }
      throw Exception(
          'No se pudieron cargar las publicaciones (${resp.statusCode})');
    } on http.ClientException {
      return offset == 0
          ? await getCachedCommunityPosts(communityId)
          : <PostModel>[];
    } on TimeoutException {
      return offset == 0
          ? await getCachedCommunityPosts(communityId)
          : <PostModel>[];
    }
  }

  static Future<List<Map<String, dynamic>>> getCommunityChatMessages(
    String communityId, {
    int limit = 60,
    String? beforeId,
  }) async {
    final uri = Uri.parse(
      '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(communityId)}/chat',
    ).replace(queryParameters: {
      'limit': '$limit',
      if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
    });
    final response = await ApiClient.authenticatedRequest(
      (headers) => http.get(uri, headers: headers).timeout(
            const Duration(seconds: 12),
          ),
      json: false,
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      throw Exception('No se pudo cargar el chat (${response.statusCode})');
    }
    final decoded = jsonDecode(response.body);
    final raw = decoded is List
        ? decoded
        : (decoded is Map ? decoded['messages'] as List? : null) ?? const [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> sendCommunityChatMessage(
    String communityId,
    String content,
  ) async {
    final uri = Uri.parse(
      '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(communityId)}/chat',
    );
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(uri, headers: headers, body: jsonEncode({'content': content}))
          .timeout(const Duration(seconds: 12)),
    );
    ApiClient.checkUnauthorized(response);
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(decoded is Map
          ? decoded['error']?.toString() ?? 'No se pudo enviar el mensaje'
          : 'No se pudo enviar el mensaje');
    }
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  }

  static Future<Map<String, dynamic>> getCommunityMembers(
    String idOrSlug, {
    int limit = 80,
    int offset = 0,
    String? query,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    };
    final uri =
        Uri.parse('${ApiClient.baseUrl}/api/communities/$idOrSlug/members')
            .replace(queryParameters: params);
    final resp = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar los miembros (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body);
    final raw = data is List
        ? data
        : ((data is Map ? data['members'] as List? : null) ?? const []);
    final members = raw
        .whereType<Map>()
        .map((m) => CommunityMemberModel.fromJson(Map<String, dynamic>.from(m)))
        .where((m) => m.id.isNotEmpty)
        .toList();
    return {
      'members': members,
      'can_manage': data is Map && data['can_manage'] == true,
      'my_role': data is Map ? data['my_role']?.toString() : null,
      'total': data is Map ? (data['total'] ?? members.length) : members.length,
    };
  }

  static Future<CommunityModel?> updateCommunity({
    required String idOrSlug,
    String? name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
    String? rules,
    bool? isPrivate,
    bool? chatEnabled,
    bool? newsEnabled,
  }) async {
    try {
      final headers = await ApiClient.authHeaders();
      final body = <String, dynamic>{
        if (name != null) 'name': name,
        if (description != null) 'description': description,
        if (category != null) 'category': category,
        if (avatarUrl != null) ...{
          'avatar_url': avatarUrl,
          'icon_url': avatarUrl,
        },
        if (bannerUrl != null) 'banner_url': bannerUrl,
        if (rules != null) 'rules': rules,
        if (isPrivate != null) 'is_private': isPrivate,
        if (chatEnabled != null) 'chat_enabled': chatEnabled,
        if (newsEnabled != null) 'news_enabled': newsEnabled,
      };
      final resp = await http
          .put(
            Uri.parse(
                '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(idOrSlug)}'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 12));
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final rawCommunity = data is Map && data['community'] is Map
            ? Map<String, dynamic>.from(data['community'] as Map)
            : (data is Map ? Map<String, dynamic>.from(data) : null);
        if (rawCommunity != null && rawCommunity['id'] != null) {
          rawCommunity['avatar_url'] ??=
              rawCommunity['icon_url'] ?? rawCommunity['iconUrl'];
          final community = CommunityModel.fromJson(rawCommunity);
          await _invalidateCommunityListCache();
          return community;
        }
      }
      final error = jsonDecode(resp.body);
      debugPrint('updateCommunity rejected (${resp.statusCode}): '
          '${error is Map ? error['error'] : resp.reasonPhrase}');
    } catch (e) {
      debugPrint('updateCommunity failed: $e');
    }
    return null;
  }

  static Future<bool> deleteCommunity(String idOrSlug) async {
    try {
      final headers = await ApiClient.authHeaders();
      final resp = await http
          .delete(
            Uri.parse(
                '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(idOrSlug)}'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 12));
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode == 200) return true;
      if (kDebugMode) {
        debugPrint('deleteCommunity rejected (${resp.statusCode})');
      }
    } catch (e) {
      debugPrint('deleteCommunity failed: $e');
    }
    return false;
  }

  static Future<bool> updateCommunityMemberRole(
    String idOrSlug,
    String memberId,
    String role,
  ) async {
    try {
      final headers = await ApiClient.authHeaders();
      final resp = await http
          .patch(
            Uri.parse(
                '${ApiClient.baseUrl}/api/communities/$idOrSlug/members/$memberId/role'),
            headers: headers,
            body: jsonEncode({'role': role}),
          )
          .timeout(const Duration(seconds: 10));
      ApiClient.checkUnauthorized(resp);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> kickCommunityMember(
      String idOrSlug, String memberId) async {
    try {
      final headers = await ApiClient.authHeaders();
      final resp = await http
          .delete(
            Uri.parse(
                '${ApiClient.baseUrl}/api/communities/$idOrSlug/members/$memberId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      ApiClient.checkUnauthorized(resp);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getCommunitySanctions(
      String idOrSlug) async {
    final uri = Uri.parse(
        '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(idOrSlug)}/sanctions');
    final response = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 12)),
    );
    ApiClient.checkUnauthorized(response);
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(decoded is Map
          ? decoded['error']?.toString() ??
              'No se pudieron cargar las sanciones'
          : 'No se pudieron cargar las sanciones');
    }
    final raw = decoded is Map ? decoded['sanctions'] as List? : null;
    return (raw ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static Future<Map<String, dynamic>> applyCommunitySanction({
    required String idOrSlug,
    required String memberId,
    required String type,
    required String duration,
    required String reason,
    bool permanent = false,
  }) async {
    final uri = Uri.parse(
        '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(idOrSlug)}/members/${Uri.encodeComponent(memberId)}/sanctions');
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(uri,
              headers: headers,
              body: jsonEncode({
                'type': type,
                'duration': duration,
                'reason': reason,
                'permanent': permanent,
              }))
          .timeout(const Duration(seconds: 12)),
    );
    ApiClient.checkUnauthorized(response);
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(decoded is Map
          ? decoded['error']?.toString() ?? 'No se pudo aplicar la sanción'
          : 'No se pudo aplicar la sanción');
    }
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  }

  static Future<void> revokeCommunitySanction({
    required String idOrSlug,
    required String memberId,
    required String type,
  }) async {
    final uri = Uri.parse(
        '${ApiClient.baseUrl}/api/communities/${Uri.encodeComponent(idOrSlug)}/members/${Uri.encodeComponent(memberId)}/sanctions/${Uri.encodeComponent(type)}');
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .delete(uri, headers: headers)
          .timeout(const Duration(seconds: 12)),
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      final decoded = response.body.isEmpty ? null : jsonDecode(response.body);
      throw Exception(decoded is Map
          ? decoded['error']?.toString() ?? 'No se pudo retirar la sanción'
          : 'No se pudo retirar la sanción');
    }
  }

  static Future<List<Map<String, dynamic>>> getCommunityCategories() async {
    try {
      final resp = await http
          .get(Uri.parse('${ApiClient.baseUrl}/api/communities/categories'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final list = (data['categories'] as List?) ?? const [];
        if (list.isNotEmpty) {
          return list
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
        }
      }
    } catch (_) {}

    // Do not invent categories or counts when the API is unavailable.
    return const [];
  }
}
