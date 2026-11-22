import 'package:flutter/material.dart';
import '../../utils/url_helper.dart';

class BadgeModel {
  const BadgeModel({
    required this.id,
    required this.name,
    this.description,
    this.iconName = 'star',
    this.customIconUrl,
    this.rarity = 'common',
    this.requiredMonths,
    this.requirementTarget,
    this.requirementType = 'manual',
    this.requirementText,
    this.owned = false,
    this.eligible = false,
    this.equipped = false,
    this.featured = false,
    this.progress = 0,
    this.monthsRemaining = 0,
    this.awardedAt,
    this.claimedAt,
  });

  final String id;
  final String name;
  final String? description;
  final String iconName;
  final String? customIconUrl;
  final String rarity;
  final int? requiredMonths;
  final int? requirementTarget;
  final String requirementType;
  final String? requirementText;
  final bool owned;
  final bool eligible;
  final bool equipped;
  final bool featured;
  final double progress;
  final int monthsRemaining;
  final DateTime? awardedAt;
  final DateTime? claimedAt;

  IconData get icon =>
      _icons[iconName.toLowerCase()] ?? Icons.workspace_premium_rounded;
  String? get iconUrl => customIconUrl;
  String? get iconEmoji => RegExp(
        r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
        unicode: true,
      ).hasMatch(iconName)
          ? iconName
          : null;

  String get normalizedRarity {
    switch (rarity.trim().toLowerCase()) {
      case 'uncommon':
      case 'poco_comun':
      case 'poco común':
        return 'uncommon';
      case 'rare':
      case 'rara':
        return 'rare';
      case 'epic':
      case 'épica':
      case 'epica':
        return 'epic';
      case 'legendary':
      case 'legendaria':
        return 'legendary';
      default:
        return 'common';
    }
  }

  String get rarityLabel {
    switch (normalizedRarity) {
      case 'uncommon':
        return 'POCO COMÚN';
      case 'rare':
        return 'RARA';
      case 'epic':
        return 'ÉPICA';
      case 'legendary':
        return 'LEGENDARIA';
      default:
        return 'COMÚN';
    }
  }

  Color get rarityColor {
    switch (normalizedRarity) {
      case 'uncommon':
        return const Color(0xFF48C987);
      case 'rare':
        return const Color(0xFF50BDEB);
      case 'epic':
        return const Color(0xFFB48AFF);
      case 'legendary':
        return const Color(0xFFFFC857);
      default:
        return const Color(0xFF9AA9A0);
    }
  }

  static const Map<String, IconData> _icons = {
    'crown': Icons.workspace_premium_rounded,
    'code': Icons.code_rounded,
    'shield': Icons.shield_rounded,
    'verified': Icons.verified_rounded,
    'rocket_launch': Icons.rocket_launch_rounded,
    'calendar_month': Icons.calendar_month_rounded,
    'event_available': Icons.event_available_rounded,
    'hourglass_bottom': Icons.hourglass_bottom_rounded,
    'cake': Icons.cake_rounded,
    'emoji_events': Icons.emoji_events_rounded,
    'diamond': Icons.diamond_rounded,
    'edit_note': Icons.edit_note_rounded,
    'favorite': Icons.favorite_rounded,
    'local_fire_department': Icons.local_fire_department_rounded,
    'auto_awesome': Icons.auto_awesome_rounded,
    'star': Icons.star_rounded,
    'chat_bubble': Icons.chat_bubble_rounded,
    'campaign': Icons.campaign_rounded,
    'trending_up': Icons.trending_up_rounded,
    'grade': Icons.grade_rounded,
    'waving_hand': Icons.waving_hand_rounded,
    'wb_sunny': Icons.wb_sunny_rounded,
    'spa': Icons.spa_rounded,
    'collections_bookmark': Icons.collections_bookmark_rounded,
    'military_tech': Icons.military_tech_rounded,
    'explore': Icons.explore_rounded,
    'foundation': Icons.foundation_rounded,
  };

  factory BadgeModel.fromJson(Map<String, dynamic> json) {
    final rawBadge = json['badges'];
    final badge = rawBadge is Map
        ? Map<String, dynamic>.from(rawBadge)
        : Map<String, dynamic>.from(json);
    final rawIcon = (badge['icon_url'] ?? '').toString().trim();
    final rawName = (badge['icon_name'] ?? '').toString().trim();
    final isUrl = rawIcon.startsWith('https://') ||
        rawIcon.startsWith('http://') ||
        rawIcon.startsWith('/') ||
        rawIcon.startsWith('uploads/');
    final iconPath = Uri.tryParse(rawIcon)?.path.toLowerCase() ?? '';
    final isSvg = iconPath.endsWith('.svg');
    final badgeName = (badge['name'] ?? json['name'] ?? '').toString();
    final fallbackIcon = _inferIconName(rawName, rawIcon, badgeName);
    final progress = double.tryParse('${json['progress'] ?? 0}') ?? 0;
    final remaining = int.tryParse('${json['months_remaining'] ?? 0}') ?? 0;
    final requiredMonths = int.tryParse(
        '${badge['required_months'] ?? json['required_months'] ?? ''}');

    return BadgeModel(
      id: (badge['id'] ?? json['id'] ?? '').toString(),
      name: badgeName.isEmpty ? 'Insignia' : badgeName,
      description: (badge['description'] ?? json['description'])?.toString(),
      iconName: rawName.isNotEmpty && rawName.toLowerCase() != 'star'
          ? rawName
          : (!isUrl && rawIcon.isNotEmpty ? rawIcon : fallbackIcon),
      customIconUrl: isUrl && !isSvg ? UrlHelper.fixMediaUrl(rawIcon) : null,
      rarity: (badge['rarity'] ?? json['rarity'] ?? 'common').toString(),
      requiredMonths: requiredMonths,
      requirementTarget: int.tryParse(
          '${badge['requirement_target'] ?? json['requirement_target'] ?? ''}'),
      requirementType: (json['requirement_type'] ??
              badge['requirement_type'] ??
              (requiredMonths != null && requiredMonths > 0
                  ? 'account_months'
                  : 'manual'))
          .toString(),
      requirementText:
          (json['requirement_text'] ?? badge['requirement_text'])?.toString(),
      owned: _bool(json['owned']) ||
          json['user_id'] != null ||
          json['awarded_at'] != null ||
          json['earned_at'] != null ||
          json['claimed_at'] != null,
      eligible: _bool(json['eligible']),
      equipped: _bool(json['equipped']),
      featured: _bool(json['featured']),
      progress: progress.clamp(0.0, 1.0).toDouble(),
      monthsRemaining: remaining < 0 ? 0 : remaining,
      awardedAt: _date(json['awarded_at'] ?? json['earned_at']),
      claimedAt: _date(json['claimed_at']),
    );
  }

  static String _inferIconName(String iconName, String iconUrl, String name) {
    final source = '$iconName $iconUrl $name'.toLowerCase();
    if (source.contains('fire') || source.contains('racha')) {
      return 'local_fire_department';
    }
    if (source.contains('code') || source.contains('developer') || source.contains('desarrollador')) {
      return 'code';
    }
    if (source.contains('pen') || source.contains('creator') || source.contains('creador')) {
      return 'edit_note';
    }
    if (source.contains('compass') || source.contains('explorer') || source.contains('explorador')) {
      return 'explore';
    }
    if (source.contains('shield')) return 'shield';
    if (source.contains('verified')) return 'verified';
    if (source.contains('crown') || source.contains('owner')) return 'crown';
    return 'star';
  }

  static bool _bool(dynamic value) =>
      value == true || value == 1 || value?.toString().toLowerCase() == 'true';

  static DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.tryParse(value.toString());
}
