/// Miembro de una comunidad (usado en listas y controles de moderación).
bool _communityJsonBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return const {'1', 'true', 'yes'}
      .contains(value?.toString().toLowerCase().trim());
}

class CommunityMemberModel {
  final String id;
  final String username;
  final String? fullName;
  final String? avatarUrl;
  final bool isVerified;
  final bool isMod;
  final bool isDev;
  final String role;
  final DateTime? joinedAt;

  const CommunityMemberModel({
    required this.id,
    required this.username,
    this.fullName,
    this.avatarUrl,
    this.isVerified = false,
    this.isMod = false,
    this.isDev = false,
    this.role = 'member',
    this.joinedAt,
  });

  String get normalizedRole {
    final r = role.toLowerCase().trim();
    if (r == 'creator') return 'owner';
    return r.isEmpty ? 'member' : r;
  }

  /// Etiqueta legible del rol dentro de la comunidad.
  String get displayRole {
    switch (normalizedRole) {
      case 'owner':
        return 'Propietario';
      case 'admin':
        return 'Administrador';
      case 'moderator':
      case 'mod':
        return 'Moderador';
      default:
        return 'Miembro';
    }
  }

  bool get isOwner => normalizedRole == 'owner';
  bool get isAdminRole => normalizedRole == 'admin';
  bool get canBeModerated => !isOwner;

  factory CommunityMemberModel.fromJson(Map<String, dynamic> json) {
    return CommunityMemberModel(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? 'usuario',
      fullName: json['full_name']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      isVerified: json['is_verified'] == true,
      isMod: json['is_mod'] == true,
      isDev: json['is_dev'] == true,
      role: (json['role']?.toString() ?? 'member').toLowerCase(),
      joinedAt: json['joined_at'] != null
          ? DateTime.tryParse(json['joined_at'].toString())
          : null,
    );
  }
}

class CommunityModel {
  final String id;
  final String name;
  final String slug;
  final String description;
  final String? avatarUrl;
  final String? bannerUrl;
  final String category;
  final String? rules;
  final String? creatorId;
  final String? creatorUsername;
  final String? creatorFullName;
  final String? creatorAvatar;
  final int membersCount;
  final int postsCount;
  final bool isPrivate;
  final bool chatEnabled;
  final bool newsEnabled;
  final bool isMember;
  final bool isOwner;
  final bool isAdminOrOwner;
  final String? userRole;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<CommunityMemberModel> recentMembers;

  String get displayName => name;
  String get iconUrl => avatarUrl ?? '';

  /// Normaliza los roles que puede devolver el backend.
  String get normalizedRole {
    if (isOwner) return 'owner';
    final r = (userRole ?? '').toLowerCase().trim();
    if (r == 'creator') return 'owner';
    if (r.isNotEmpty) return r;
    return isMember ? 'member' : 'guest';
  }

  bool get canManage => isOwner || normalizedRole == 'admin';

  bool get canModerate =>
      canManage || normalizedRole == 'moderator' || normalizedRole == 'mod';

  /// Etiqueta legible del rol actual del usuario en la comunidad.
  String get roleLabel {
    switch (normalizedRole) {
      case 'owner':
        return 'Dueño';
      case 'admin':
        return 'Administrador';
      case 'moderator':
      case 'mod':
        return 'Moderador';
      case 'member':
        return 'Miembro';
      default:
        return 'Visitante';
    }
  }

  CommunityModel({
    required this.id,
    required this.name,
    required this.slug,
    this.description = '',
    this.avatarUrl,
    this.bannerUrl,
    this.category = 'general',
    this.rules,
    this.creatorId,
    this.creatorUsername,
    this.creatorFullName,
    this.creatorAvatar,
    this.membersCount = 1,
    this.postsCount = 0,
    this.isPrivate = false,
    this.chatEnabled = false,
    this.newsEnabled = false,
    this.isMember = false,
    this.isOwner = false,
    this.isAdminOrOwner = false,
    this.userRole,
    this.createdAt,
    this.updatedAt,
    this.recentMembers = const [],
  });

  CommunityModel copyWith({
    String? id,
    String? name,
    String? slug,
    String? description,
    String? avatarUrl,
    String? bannerUrl,
    String? category,
    String? rules,
    String? creatorId,
    String? creatorUsername,
    String? creatorFullName,
    String? creatorAvatar,
    int? membersCount,
    int? postsCount,
    bool? isPrivate,
    bool? chatEnabled,
    bool? newsEnabled,
    bool? isMember,
    bool? isOwner,
    bool? isAdminOrOwner,
    String? userRole,
    bool clearUserRole = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<CommunityMemberModel>? recentMembers,
  }) {
    return CommunityModel(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      description: description ?? this.description,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      category: category ?? this.category,
      rules: rules ?? this.rules,
      creatorId: creatorId ?? this.creatorId,
      creatorUsername: creatorUsername ?? this.creatorUsername,
      creatorFullName: creatorFullName ?? this.creatorFullName,
      creatorAvatar: creatorAvatar ?? this.creatorAvatar,
      membersCount: membersCount ?? this.membersCount,
      postsCount: postsCount ?? this.postsCount,
      isPrivate: isPrivate ?? this.isPrivate,
      chatEnabled: chatEnabled ?? this.chatEnabled,
      newsEnabled: newsEnabled ?? this.newsEnabled,
      isMember: isMember ?? this.isMember,
      isOwner: isOwner ?? this.isOwner,
      isAdminOrOwner: isAdminOrOwner ?? this.isAdminOrOwner,
      userRole: clearUserRole ? null : userRole ?? this.userRole,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      recentMembers: recentMembers ?? this.recentMembers,
    );
  }

  factory CommunityModel.fromJson(Map<String, dynamic> json) {
    final resolvedSlug = (json['slug'] ?? json['name'] ?? '').toString();
    final owner =
        _communityJsonBool(json['is_owner']) || json['user_role'] == 'owner';
    final adminOrOwner = _communityJsonBool(json['is_admin_or_owner']) || owner;

    List<CommunityMemberModel> members = const [];
    final rawMembers = json['recent_members'];
    if (rawMembers is List) {
      members = rawMembers
          .whereType<Map>()
          .map((m) =>
              CommunityMemberModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }

    return CommunityModel(
      id: json['id']?.toString() ?? '',
      name: json['displayName']?.toString() ??
          json['display_name']?.toString() ??
          json['name']?.toString() ??
          'Comunidad',
      slug: resolvedSlug,
      description: json['description']?.toString() ?? '',
      avatarUrl: json['iconUrl']?.toString() ??
          json['icon_url']?.toString() ??
          json['avatar_url']?.toString(),
      bannerUrl:
          json['bannerUrl']?.toString() ?? json['banner_url']?.toString(),
      category: json['category']?.toString() ?? 'general',
      rules: json['rules']?.toString(),
      creatorId: json['creator_id']?.toString(),
      creatorUsername: json['creator_username']?.toString(),
      creatorFullName: json['creator_full_name']?.toString(),
      creatorAvatar: json['creator_avatar']?.toString(),
      membersCount: int.tryParse(
            (json['member_count'] ?? json['members_count'])?.toString() ?? '',
          ) ??
          1,
      postsCount: int.tryParse(json['posts_count']?.toString() ?? '') ?? 0,
      isPrivate: _communityJsonBool(json['is_private']),
      chatEnabled:
          _communityJsonBool(json['chat_enabled'] ?? json['chatEnabled']),
      newsEnabled:
          _communityJsonBool(json['news_enabled'] ?? json['newsEnabled']),
      isMember: _communityJsonBool(
          json['is_member'] ?? json['isMember'] ?? json['joined']),
      isOwner: owner,
      isAdminOrOwner: adminOrOwner,
      userRole: (json['user_role'] ?? json['userRole'])?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
      recentMembers: members,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'description': description,
      'avatar_url': avatarUrl,
      'banner_url': bannerUrl,
      'category': category,
      'rules': rules,
      'creator_id': creatorId,
      'creator_username': creatorUsername,
      'creator_full_name': creatorFullName,
      'creator_avatar': creatorAvatar,
      'members_count': membersCount,
      'posts_count': postsCount,
      'is_private': isPrivate,
      'chat_enabled': chatEnabled,
      'news_enabled': newsEnabled,
      'is_member': isMember,
      'is_owner': isOwner,
      'is_admin_or_owner': isAdminOrOwner,
      'user_role': userRole,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}
