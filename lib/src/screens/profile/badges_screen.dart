import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/badges/badge_model.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/badge_icon.dart';
import '../../widgets/common/liquid_glass.dart';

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
  List<BadgeModel> _badges = const [];
  List<String> _featuredIds = const [];
  String? _equippedId;
  String _filter = 'Todas';
  bool _loading = true;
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
        _featuredIds = badges
            .where((badge) => badge.featured)
            .map((badge) => badge.id)
            .toList();
        final equipped = badges.where((badge) => badge.equipped).toList();
        _equippedId = equipped.isEmpty ? null : equipped.first.id;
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

  List<BadgeModel> get _visibleBadges {
    final badges = _badges.where((badge) {
      if (_filter == 'Conseguidas') {
        return badge.owned;
      }
      if (_filter == 'En progreso') {
        return !badge.owned && badge.requirementType != 'admin';
      }
      return true;
    }).toList();
    final featuredRank = <String, int>{
      for (var i = 0; i < _featuredIds.length; i++) _featuredIds[i]: i,
    };
    badges.sort((a, b) {
      final aRank = featuredRank[a.id];
      final bRank = featuredRank[b.id];
      if (aRank != null || bRank != null) {
        if (aRank == null) return 1;
        if (bRank == null) return -1;
        return aRank.compareTo(bRank);
      }
      if (a.owned != b.owned) return a.owned ? -1 : 1;
      const rarityOrder = {
        'legendary': 0,
        'epic': 1,
        'rare': 2,
        'uncommon': 3,
        'common': 4,
      };
      final rarityComparison = (rarityOrder[a.normalizedRarity] ?? 5)
          .compareTo(rarityOrder[b.normalizedRarity] ?? 5);
      if (rarityComparison != 0) return rarityComparison;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return badges;
  }

  Future<void> _claim(BadgeModel badge) async {
    final claimed = await ApiService.claimBadge(badge.id);
    if (!mounted) return;
    if (!claimed) {
      _message(
          'No se pudo desbloquear. Actualiza la colección e inténtalo de nuevo.');
      return;
    }
    await _load();
    if (mounted) await _showUnlockAnimation(badge);
  }

  Future<void> _showUnlockAnimation(BadgeModel badge) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Insignia desbloqueada',
      barrierColor: Colors.black.withValues(alpha: .72),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (context, animation, secondaryAnimation) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(28),
              border:
                  Border.all(color: badge.rarityColor.withValues(alpha: .65)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .45, end: 1),
                  duration: const Duration(milliseconds: 650),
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
                    size: 48,
                    showTooltip: false,
                    simple: true,
                  ),
                ),
                const SizedBox(height: 20),
                const Text('¡Insignia desbloqueada!',
                    style:
                        TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(badge.name,
                    style: TextStyle(
                        color: badge.rarityColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                    badge.description?.trim().isNotEmpty == true
                        ? badge.description!
                        : 'Ya puedes equiparla y mostrarla en tu perfil.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Genial')),
              ],
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, __, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
            scale:
                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
            child: child),
      ),
    );
  }

  Future<void> _equip(BadgeModel badge) async {
    final colors = AppColors.of(context);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Vista previa del perfil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Así se verá «${badge.name}» junto a tu nombre:',
                textAlign: TextAlign.center),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.cardElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                      backgroundColor: colors.primary.withValues(alpha: .18),
                      child: AdaptiveIcon(Icons.person_rounded, color: colors.primary)),
                  const SizedBox(width: 12),
                  const Expanded(
                      child: Text('Tu perfil',
                          style: TextStyle(fontWeight: FontWeight.w800))),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: .65, end: 1),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    builder: (_, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: BadgeIcon(
                      badgeId: badge.id,
                      badgeName: badge.name,
                      iconUrl: badge.iconUrl,
                      iconText: badge.iconEmoji,
                      iconData: badge.icon,
                      accentColor: badge.rarityColor,
                      size: 18,
                      simple: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(badge.rarityLabel,
                style: TextStyle(
                    color: badge.rarityColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Equipar')),
        ],
      ),
    );
    if (accepted != true) return;
    final success = await ApiService.equipBadge(badge.id);
    if (!mounted) return;
    if (!success) {
      _message(
          'No se pudo equipar. Comprueba que la insignia siga en tu colección.');
      return;
    }
    setState(() => _equippedId = badge.id);
    _message('Insignia equipada en tu perfil.');
  }

  Future<void> _clearEquipped() async {
    final success = await ApiService.equipBadge(null);
    if (!mounted) return;
    if (success) {
      setState(() => _equippedId = null);
      _message('Insignia quitada del perfil.');
    } else {
      _message('No se pudo actualizar el perfil.');
    }
  }

  Future<void> _toggleFeatured(BadgeModel badge) async {
    final next = [..._featuredIds];
    if (next.contains(badge.id)) {
      next.remove(badge.id);
    } else {
      if (next.length >= 3) {
        _message('Puedes destacar un máximo de 3 insignias.');
        return;
      }
      next.add(badge.id);
    }
    final saved = await ApiService.setFeaturedBadgeIds(next);
    if (!mounted) return;
    if (saved) {
      setState(() => _featuredIds = next);
      _message(next.contains(badge.id)
          ? 'Insignia destacada en tu perfil.'
          : 'Insignia retirada de destacados.');
    } else {
      _message('No se pudieron guardar los cambios.');
    }
  }

  Future<void> _reorderFeatured() async {
    final ordered = [..._featuredIds];
    if (ordered.length < 2) return;
    final savedOrder = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Orden de insignias destacadas'),
          content: SizedBox(
            width: 360,
            height: 280,
            child: ReorderableListView.builder(
              itemCount: ordered.length,
              onReorderItem: (oldIndex, newIndex) {
                setDialogState(() {
                  final id = ordered.removeAt(oldIndex);
                  ordered.insert(newIndex, id);
                });
              },
              itemBuilder: (context, index) {
                final badge =
                    _badges.firstWhere((item) => item.id == ordered[index]);
                return ListTile(
                  key: ValueKey(badge.id),
                  leading: BadgeIcon(
                      badgeId: badge.id,
                      badgeName: badge.name,
                      iconUrl: badge.iconUrl,
                      iconText: badge.iconEmoji,
                      iconData: badge.icon,
                      accentColor: badge.rarityColor,
                      size: 16,
                      simple: true),
                  title: Text(badge.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: const AdaptiveIcon(Icons.drag_handle_rounded),
                );
              },
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, ordered),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (savedOrder == null) return;
    final saved = await ApiService.setFeaturedBadgeIds(savedOrder);
    if (!mounted) return;
    if (saved) {
      setState(() => _featuredIds = savedOrder);
      _message('Orden actualizado.');
    } else {
      _message('No se pudo guardar el orden.');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final ownedCount = _badges.where((badge) => badge.owned).length;
    final visible = _visibleBadges;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Insignias'),
        actions: [
          if (widget.isOwn && _featuredIds.length > 1)
            IconButton(
                tooltip: 'Ordenar insignias destacadas',
                onPressed: _reorderFeatured,
                icon: const AdaptiveIcon(Icons.swap_vert_rounded)),
          IconButton(
              tooltip: 'Actualizar colección',
              onPressed: _loading ? null : _load,
              icon: const AdaptiveIcon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _StateMessage(message: _error!, onRetry: _load)
              : _badges.isEmpty
                  ? const _StateMessage(
                      message: 'Todavía no hay insignias en esta colección.')
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: _CollectionSummary(
                                count: ownedCount,
                                total: _badges.length,
                                featuredCount: _featuredIds.length,
                                colors: colors,
                              ),
                            ),
                          ),
                          if (widget.isOwn)
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: 58,
                                child: ListView(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    for (final filter in const [
                                      'Todas',
                                      'Conseguidas',
                                      'En progreso'
                                    ])
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8),
                                        child: ChoiceChip(
                                          label: Text(filter),
                                          selected: _filter == filter,
                                          showCheckmark: false,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          side: BorderSide(
                                            color: _filter == filter
                                                ? colors.primary
                                                    .withValues(alpha: .75)
                                                : colors.border,
                                          ),
                                          backgroundColor: colors.card,
                                          selectedColor: colors.primary
                                              .withValues(alpha: .20),
                                          labelStyle: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: _filter == filter
                                                ? colors.text
                                                : colors.subtext,
                                          ),
                                          onSelected: (_) =>
                                              setState(() => _filter = filter),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          if (widget.isOwn && _featuredIds.isNotEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 2, 16, 10),
                                child: _FeaturedStrip(
                                  ids: _featuredIds,
                                  badges: _badges,
                                  onReorder: _reorderFeatured,
                                  colors: colors,
                                ),
                              ),
                            ),
                          if (visible.isEmpty)
                            const SliverFillRemaining(
                              hasScrollBody: false,
                              child: _StateMessage(
                                  message: 'No hay insignias en este filtro.'),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                              sliver: SliverList.builder(
                                itemCount: visible.length,
                                itemBuilder: (context, index) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _BadgeCard(
                                    key: ValueKey(visible[index].id),
                                    badge: visible[index],
                                    isOwn: widget.isOwn,
                                    equipped: _equippedId == visible[index].id,
                                    featured: _featuredIds
                                        .contains(visible[index].id),
                                    onClaim: () => _claim(visible[index]),
                                    onEquip: () => _equip(visible[index]),
                                    onClearEquipped: _clearEquipped,
                                    onToggleFeatured: () =>
                                        _toggleFeatured(visible[index]),
                                    colors: colors,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
    );
  }
}

class _CollectionSummary extends StatelessWidget {
  const _CollectionSummary(
      {required this.count,
      required this.total,
      required this.featuredCount,
      required this.colors});
  final int count;
  final int total;
  final int featuredCount;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : count / total;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF1F9D5C), Color(0xFF0C5F38)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFF3FD98A).withValues(alpha: .45)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10D466).withValues(alpha: .22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .16),
                shape: BoxShape.circle,
              ),
              child: const AdaptiveIcon(Icons.workspace_premium_rounded,
                  color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text('$count de $total conseguidas',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800))),
            if (featuredCount > 0)
              Text('$featuredCount/3 destacadas',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .8),
                      fontSize: 11,
                      fontWeight: FontWeight.w700))
          ]),
          const SizedBox(height: 14),
          ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: .22),
                  color: Colors.white)),
        ],
      ),
    );
  }
}

class _FeaturedStrip extends StatelessWidget {
  const _FeaturedStrip(
      {required this.ids,
      required this.badges,
      required this.onReorder,
      required this.colors});
  final List<String> ids;
  final List<BadgeModel> badges;
  final VoidCallback onReorder;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 18,
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Row(
        children: [
          Expanded(
              child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                Text('En el perfil',
                    style: TextStyle(
                        color: colors.subtext,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
                for (final id in ids)
                  if (badges.any((badge) => badge.id == id))
                    Builder(builder: (context) {
                      final badge = badges.firstWhere((item) => item.id == id);
                      return Tooltip(
                          message: badge.name,
                          child: BadgeIcon(
                              badgeId: badge.id,
                              badgeName: badge.name,
                              iconUrl: badge.iconUrl,
                              iconText: badge.iconEmoji,
                              iconData: badge.icon,
                              accentColor: badge.rarityColor,
                              size: 15,
                              simple: true));
                    })
              ])),
          if (ids.length > 1)
            IconButton(
                tooltip: 'Cambiar orden',
                onPressed: onReorder,
                icon: AdaptiveIcon(Icons.reorder_rounded,
                    color: colors.subtext, size: 20)),
        ],
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard(
      {super.key,
      required this.badge,
      required this.isOwn,
      required this.equipped,
      required this.featured,
      required this.onClaim,
      required this.onEquip,
      required this.onClearEquipped,
      required this.onToggleFeatured,
      required this.colors});
  final BadgeModel badge;
  final bool isOwn;
  final bool equipped;
  final bool featured;
  final VoidCallback onClaim;
  final VoidCallback onEquip;
  final VoidCallback onClearEquipped;
  final VoidCallback onToggleFeatured;
  final AppColors colors;

  String get _requirement {
    if (badge.owned) return 'Desbloqueada';
    if (badge.requirementText?.trim().isNotEmpty == true) {
      return badge.requirementText!.trim();
    }
    if (badge.requirementType == 'admin' || badge.requiredMonths == null) {
      return 'Se concede por mérito, en eventos oficiales o por el equipo Kirux.';
    }
    if (badge.eligible) return 'Ya cumples los requisitos para reclamarla.';
    if (badge.monthsRemaining == 1) return 'Te falta 1 mes de antigüedad.';
    return 'Te faltan ${badge.monthsRemaining} meses de antigüedad.';
  }

  @override
  Widget build(BuildContext context) {
    final locked = !badge.owned;
    final awardedAt = badge.awardedAt ?? badge.claimedAt;
    return Semantics(
      container: true,
      label:
          '${badge.name}, ${badge.rarityLabel}, ${badge.owned ? 'conseguida' : 'bloqueada'}',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: badge.owned
                ? colors.primary.withValues(alpha: .45)
                : colors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Opacity(
                  opacity: locked ? .68 : 1,
                  child: BadgeIcon(
                      badgeId: badge.id,
                      badgeName: badge.name,
                      iconUrl: badge.iconUrl,
                      iconText: badge.iconEmoji,
                      iconData: badge.icon,
                      accentColor: badge.rarityColor,
                      size: 32,
                      simple: true)),
              const SizedBox(width: 13),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(badge.name,
                        style: TextStyle(
                            color: colors.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      _Tag(label: badge.rarityLabel, color: badge.rarityColor),
                      if (badge.owned)
                        const _Tag(
                            label: 'CONSEGUIDA', color: Color(0xFF38C987)),
                      if (equipped)
                        const _Tag(label: 'EQUIPADA', color: Color(0xFF50BDEB)),
                      if (featured)
                        const _Tag(label: 'DESTACADA', color: Color(0xFFB48AFF))
                    ])
                  ])),
              if (locked)
                AdaptiveIcon(Icons.lock_outline_rounded,
                    color: colors.subtext, size: 19),
            ]),
            if (badge.description?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(badge.description!,
                  style: TextStyle(color: colors.subtext, height: 1.35)),
            ],
            if (isOwn && locked) ...[
              const SizedBox(height: 12),
              Text(_requirement,
                  style: TextStyle(
                      color:
                          badge.eligible ? badge.rarityColor : colors.subtext,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              if (badge.requirementType != 'admin') ...[
                const SizedBox(height: 8),
                ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                        value: badge.progress,
                        minHeight: 6,
                        backgroundColor: colors.border,
                        color: badge.rarityColor)),
              ],
            ],
            if (badge.owned && awardedAt != null) ...[
              const SizedBox(height: 10),
              Text(
                  'Obtenida el ${MaterialLocalizations.of(context).formatMediumDate(awardedAt.toLocal())}',
                  style: TextStyle(color: colors.subtext, fontSize: 12)),
            ],
            if (isOwn && badge.owned) ...[
              const SizedBox(height: 13),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                    onPressed: equipped ? onClearEquipped : onEquip,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(
                          color: colors.primary.withValues(alpha: .55)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    icon: AdaptiveIcon(
                        equipped
                            ? Icons.check_circle_rounded
                            : Icons.visibility_rounded,
                        size: 16),
                    label:
                        Text(equipped ? 'Quitar' : 'Vista previa y equipar')),
                OutlinedButton.icon(
                    onPressed: onToggleFeatured,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(
                          color: colors.primary.withValues(alpha: .55)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    icon: AdaptiveIcon(
                        featured
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16),
                    label:
                        Text(featured ? 'Quitar de destacados' : 'Destacar')),
              ]),
            ] else if (isOwn && badge.eligible && !badge.owned) ...[
              const SizedBox(height: 13),
              FilledButton.icon(
                  onPressed: onClaim,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  icon: const AdaptiveIcon(Icons.lock_open_rounded, size: 16),
                  label: const Text('Desbloquear')),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: .35))),
        child: Text(label,
            style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: .35)),
      );
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AdaptiveIcon(Icons.workspace_premium_outlined,
                size: 46, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const AdaptiveIcon(Icons.refresh_rounded),
                  label: const Text('Reintentar'))
            ],
          ]),
        ),
      );
}
