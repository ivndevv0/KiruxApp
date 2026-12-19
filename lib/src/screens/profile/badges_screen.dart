import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/badges/badge_model.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/badge_icon.dart';

class BadgesScreen extends StatefulWidget {
  const BadgesScreen({
    super.key,
    required this.userId,
    required this.isOwn,
  });

  final String userId;
  final bool isOwn;

  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> {
  static const int _maxEquippedBadges = 8;
  List<BadgeModel> _badges = const [];
  Set<String> _equippedIds = <String>{};
  bool _loading = true;
  bool _customizeMode = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final badges = widget.isOwn
          ? await ApiService.getBadgeCollection()
          : await ApiService.getUserBadges(widget.userId);
      if (!mounted) return;
      setState(() {
        _badges = badges;
        _equippedIds = badges
            .where((badge) => badge.equipped)
            .map((badge) => badge.id)
            .toSet();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar las insignias.';
        _loading = false;
      });
    }
  }

  List<BadgeModel> _sortBadges(List<BadgeModel> source) {
    final list = List<BadgeModel>.from(source);
    const rarityOrder = {
      'legendary': 0,
      'epic': 1,
      'rare': 2,
      'uncommon': 3,
      'common': 4,
    };
    list.sort((a, b) {
      final aEq = _equippedIds.contains(a.id);
      final bEq = _equippedIds.contains(b.id);
      if (a.owned && b.owned && aEq != bEq) return aEq ? -1 : 1;
      if (!a.owned && !b.owned && a.eligible != b.eligible) {
        return a.eligible ? -1 : 1;
      }
      final rCmp = (rarityOrder[a.normalizedRarity] ?? 5)
          .compareTo(rarityOrder[b.normalizedRarity] ?? 5);
      if (rCmp != 0) return rCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  List<BadgeModel> get _ownedBadges =>
      _sortBadges(_badges.where((b) => b.owned).toList());

  List<BadgeModel> get _lockedBadges =>
      _sortBadges(_badges.where((b) => !b.owned).toList());

  Future<bool> _claim(BadgeModel badge) async {
    final claimed = await ApiService.claimBadge(badge.id);
    if (!mounted) return false;
    if (!claimed) {
      _message(
          'No se pudo desbloquear. Actualiza la colección e inténtalo de nuevo.');
      return false;
    }
    await _load();
    if (mounted) await _showUnlockAnimation(badge);
    return true;
  }

  Future<void> _showUnlockAnimation(BadgeModel badge) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Insignia desbloqueada',
      barrierColor: Colors.black.withValues(alpha: .72),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: AppColors.of(context).cardElevated,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: badge.rarityColor.withValues(alpha: .55)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .45, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: BadgeIcon(
                    badgeId: badge.id,
                    badgeName: badge.name,
                    iconUrl: badge.iconUrl,
                    iconText: badge.iconEmoji,
                    iconData: badge.icon,
                    accentColor: badge.rarityColor,
                    size: 56,
                    showTooltip: false,
                    simple: true,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  badge.name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.of(context).text,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Desbloqueada',
                  style: TextStyle(
                    color: badge.rarityColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  badge.description?.trim().isNotEmpty == true
                      ? badge.description!
                      : 'Ya puedes equiparla en tu perfil.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.of(context).subtext,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.of(context).primary,
                      foregroundColor: AppColors.of(context).onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Genial',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, __, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: child,
        ),
      ),
    );
  }

  Future<bool> _toggleEquip(BadgeModel badge) async {
    final currentlyEquipped = _equippedIds.contains(badge.id);
    if (!currentlyEquipped && _equippedIds.length >= _maxEquippedBadges) {
      _message('Puedes equipar hasta $_maxEquippedBadges insignias a la vez.');
      return false;
    }
    HapticFeedback.selectionClick();
    final nextEquipped = !currentlyEquipped;
    final success =
        await ApiService.equipBadge(badge.id, equipped: nextEquipped);
    if (!mounted) return false;
    if (!success) {
      _message(
        nextEquipped
            ? 'No se pudo equipar. Comprueba que siga en tu colección.'
            : 'No se pudo actualizar el perfil.',
      );
      return false;
    }
    setState(() {
      final updated = Set<String>.from(_equippedIds);
      if (nextEquipped) {
        updated.add(badge.id);
      } else {
        updated.remove(badge.id);
      }
      _equippedIds = updated;
    });
    _message(
      nextEquipped
          ? 'Insignia equipada en tu perfil.'
          : 'Insignia quitada del perfil.',
    );
    return true;
  }

  String _rarityTitle(BadgeModel badge) {
    switch (badge.normalizedRarity) {
      case 'uncommon':
        return 'Poco común';
      case 'rare':
        return 'Rara';
      case 'epic':
        return 'Épica';
      case 'legendary':
        return 'Legendaria';
      default:
        return 'Común';
    }
  }

  String _requirementCopy(BadgeModel badge) {
    if (badge.description?.trim().isNotEmpty == true) {
      return badge.description!.trim();
    }
    if (badge.requirementText?.trim().isNotEmpty == true) {
      return badge.requirementText!.trim();
    }
    if (badge.owned) {
      return 'Esta insignia forma parte de tu colección en Kirux.';
    }
    if (badge.requirementType == 'admin' || badge.requiredMonths == null) {
      return 'Se desbloquea por mérito, eventos oficiales o reconocimiento del equipo Kirux.';
    }
    if (badge.eligible) {
      return 'Ya cumples los requisitos para desbloquear esta insignia.';
    }
    if (badge.monthsRemaining == 1) {
      return 'Te falta 1 mes de antigüedad para desbloquearla.';
    }
    return 'Te faltan ${badge.monthsRemaining} meses de antigüedad para desbloquearla.';
  }

  void _openBadgeDetail(BadgeModel badge) {
    final colors = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isEquipped = _equippedIds.contains(badge.id);
            final awardedAt = badge.awardedAt ?? badge.claimedAt;
            final dateLabel = awardedAt != null
                ? MaterialLocalizations.of(ctx)
                    .formatMediumDate(awardedAt.toLocal())
                : null;
            final subtitle = badge.owned
                ? '${_rarityTitle(badge)} • ${isEquipped ? 'Equipada' : 'Desbloqueada'}${dateLabel != null ? ' · $dateLabel' : ''}'
                : '${_rarityTitle(badge)} • ${badge.eligible ? 'Lista para desbloquear' : 'Bloqueada'}';

            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.cardElevated,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border(
                  top: BorderSide(color: colors.border.withValues(alpha: 0.7)),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.subtext.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Opacity(
                        opacity: badge.owned ? 1.0 : 0.85,
                        child: BadgeIcon(
                          badgeId: badge.id,
                          badgeName: badge.name,
                          iconUrl: badge.iconUrl,
                          iconText: badge.iconEmoji,
                          iconData: badge.icon,
                          accentColor: badge.rarityColor,
                          size: 76,
                          showTooltip: false,
                          simple: true,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        badge.name.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: colors.border.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _requirementCopy(badge),
                              style: TextStyle(
                                color: colors.text.withValues(alpha: 0.92),
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                            if (widget.isOwn &&
                                !badge.owned &&
                                badge.requirementType != 'admin') ...[
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: badge.progress.clamp(0.0, 1.0),
                                  minHeight: 6,
                                  backgroundColor: colors.border,
                                  color: badge.rarityColor,
                                ),
                              ),
                            ],
                            if (widget.isOwn && badge.owned) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: FilledButton(
                                  onPressed: () async {
                                    final ok = await _toggleEquip(badge);
                                    if (ok && ctx.mounted) {
                                      setSheetState(() {});
                                    }
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: isEquipped
                                        ? colors.inputBg
                                        : colors.primary,
                                    foregroundColor: isEquipped
                                        ? colors.text
                                        : colors.onPrimary,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: isEquipped
                                          ? BorderSide(color: colors.border)
                                          : BorderSide.none,
                                    ),
                                  ),
                                  child: Text(
                                    isEquipped
                                        ? 'Quitar del perfil'
                                        : 'Equipar en tu perfil',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ] else if (widget.isOwn &&
                                !badge.owned &&
                                badge.eligible) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: FilledButton(
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _claim(badge);
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: colors.primary,
                                    foregroundColor: colors.onPrimary,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Desbloquear insignia',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
      ));
  }

  Widget _buildGrid(List<BadgeModel> items, AppColors colors,
      {required bool lockedSection}) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.0,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final badge = items[index];
            final equipped = _equippedIds.contains(badge.id);
            return _BadgeGridTile(
              key: ValueKey(badge.id),
              badge: badge,
              locked: lockedSection,
              equipped: equipped,
              customizeMode: _customizeMode && !lockedSection,
              colors: colors,
              onTap: () {
                if (_customizeMode && !lockedSection && widget.isOwn) {
                  _toggleEquip(badge);
                } else {
                  _openBadgeDetail(badge);
                }
              },
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final owned = _ownedBadges;
    final locked = _lockedBadges;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.close_rounded, color: colors.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isOwn ? 'Tus insignias' : 'Insignias',
          style: TextStyle(
            color: colors.text,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar colección',
            onPressed: _loading ? null : _load,
            icon: AdaptiveIcon(Icons.refresh_rounded, color: colors.subtext),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _StateMessage(message: _error!, onRetry: _load)
              : _badges.isEmpty
                  ? const _StateMessage(
                      message: 'Todavía no hay insignias en esta colección.')
                  : Column(
                      children: [
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: _load,
                            color: colors.primary,
                            child: CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                if (_customizeMode && widget.isOwn)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 6, 16, 6),
                                      child: Text(
                                        'Toca las insignias que quieras mostrar en tu perfil (${_equippedIds.length}/$_maxEquippedBadges)',
                                        style: TextStyle(
                                          color: colors.primary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 14, 16, 12),
                                    child: Text(
                                      widget.isOwn
                                          ? 'Tus insignias'
                                          : 'Conseguidas',
                                      style: TextStyle(
                                        color: colors.text,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (owned.isEmpty)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 12),
                                      child: Text(
                                        'Aún no tienes insignias desbloqueadas.',
                                        style: TextStyle(
                                          color: colors.subtext,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  _buildGrid(owned, colors,
                                      lockedSection: false),
                                if (widget.isOwn && locked.isNotEmpty) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 26, 16, 12),
                                      child: Text(
                                        'Disponible para desbloquear',
                                        style: TextStyle(
                                          color: colors.text,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _buildGrid(locked, colors,
                                      lockedSection: true),
                                ],
                                const SliverToBoxAdapter(
                                  child: SizedBox(height: 28),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (widget.isOwn && owned.isNotEmpty)
                          SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                              child: SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: FilledButton(
                                  onPressed: () => setState(
                                      () => _customizeMode = !_customizeMode),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _customizeMode
                                        ? colors.primary
                                        : colors.cardElevated,
                                    foregroundColor: _customizeMode
                                        ? colors.onPrimary
                                        : colors.text,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: _customizeMode
                                          ? BorderSide.none
                                          : BorderSide(
                                              color: colors.border
                                                  .withValues(alpha: 0.7),
                                            ),
                                    ),
                                  ),
                                  child: Text(
                                    _customizeMode
                                        ? 'Listo (${_equippedIds.length}/$_maxEquippedBadges)'
                                        : 'Personaliza tus insignias',
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
    );
  }
}

class _BadgeGridTile extends StatelessWidget {
  const _BadgeGridTile({
    super.key,
    required this.badge,
    required this.locked,
    required this.equipped,
    required this.customizeMode,
    required this.colors,
    required this.onTap,
  });

  final BadgeModel badge;
  final bool locked;
  final bool equipped;
  final bool customizeMode;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = equipped
        ? colors.primary.withValues(alpha: customizeMode ? 0.95 : 0.6)
        : (locked && badge.eligible
            ? badge.rarityColor.withValues(alpha: 0.7)
            : colors.border.withValues(alpha: 0.45));

    return Semantics(
      button: true,
      label:
          '${badge.name}, ${locked ? 'bloqueada' : (equipped ? 'equipada' : 'conseguida')}',
      child: Material(
        color: colors.cardElevated,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: equipped && customizeMode ? 2.0 : 1.0,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Opacity(
                    opacity: locked ? 0.65 : 1.0,
                    child: BadgeIcon(
                      badgeId: badge.id,
                      badgeName: badge.name,
                      iconUrl: badge.iconUrl,
                      iconText: badge.iconEmoji,
                      iconData: badge.icon,
                      accentColor: badge.rarityColor,
                      size: 40,
                      showTooltip: false,
                      simple: true,
                    ),
                  ),
                ),
                if (equipped)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: colors.onPrimary,
                      ),
                    ),
                  )
                else if (locked && badge.eligible)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.subtext, fontSize: 14),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
