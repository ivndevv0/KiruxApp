import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/user/user_model.dart';
import '../admin_theme.dart';

class AdminStatsTab extends StatelessWidget {
  final Map<String, dynamic> stats;
  final UserModel? myProfile;
  final VoidCallback onRefresh;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenLogs;

  const AdminStatsTab({
    super.key,
    required this.stats,
    required this.myProfile,
    required this.onRefresh,
    required this.onOpenReports,
    required this.onOpenLogs,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final role = myProfile?.staffRole ?? StaffRole.mod;

    final reportsPending = int.tryParse('${stats['reportsPending'] ?? 0}') ?? 0;
    final stickersPending =
        int.tryParse('${stats['stickersPending'] ?? 0}') ?? 0;

    final kpis = <_KpiItem>[
      _KpiItem(
        label: 'Usuarios totales',
        value: '${stats['users'] ?? 0}',
        icon: Icons.people_alt_rounded,
        iconColor: p.info,
      ),
      _KpiItem(
        label: 'Posts publicados',
        value: '${stats['posts'] ?? 0}',
        icon: Icons.article_rounded,
        iconColor: p.accent,
      ),
      _KpiItem(
        label: 'Activos (24 h)',
        value: '${stats['activeToday'] ?? 0}',
        icon: Icons.bolt_rounded,
        iconColor: p.success,
      ),
      _KpiItem(
        label: 'Reportes pendientes',
        value: '$reportsPending',
        icon: Icons.flag_rounded,
        iconColor: reportsPending > 0 ? p.warning : p.subtext,
        highlightValue: reportsPending > 0,
      ),
      _KpiItem(
        label: 'Comentarios',
        value: '${stats['comments'] ?? 0}',
        icon: Icons.chat_bubble_rounded,
        iconColor: p.purple,
      ),
      _KpiItem(
        label: 'Me gusta',
        value: '${stats['likes'] ?? 0}',
        icon: Icons.favorite_rounded,
        iconColor: p.error,
      ),
      _KpiItem(
        label: 'Baneados',
        value: '${stats['banned'] ?? 0}',
        icon: Icons.block_rounded,
        iconColor: p.warning,
      ),
      _KpiItem(
        label: 'Stickers pendientes',
        value: '$stickersPending',
        icon: Icons.auto_awesome_rounded,
        iconColor: stickersPending > 0 ? p.purple : p.subtext,
        highlightValue: stickersPending > 0,
      ),
    ];

    final roleDescription = role == StaffRole.owner
        ? 'Acceso máximo · Owner / CEO'
        : role == StaffRole.dev
            ? 'Control total · Configuración y sistema'
            : role == StaffRole.admin
                ? 'Gestión comunitaria y moderación'
                : 'Moderación de posts y reportes';

    final roleIcon = role == StaffRole.owner
        ? Icons.workspace_premium_rounded
        : role == StaffRole.dev
            ? Icons.code_rounded
            : role == StaffRole.admin
                ? Icons.bolt_rounded
                : Icons.shield_rounded;

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      color: p.accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          AdminCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: AdaptiveIcon(roleIcon, color: p.accent, size: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '@${myProfile?.username ?? "staff"}',
                        style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        roleDescription,
                        style: TextStyle(color: p.subtext, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                AdminStatusPill(label: role.label, color: p.accent),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const AdminSectionHeader(
            title: 'Métricas de la plataforma',
            icon: Icons.analytics_outlined,
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
            ),
            itemCount: kpis.length,
            itemBuilder: (_, i) {
              final item = kpis[i];
              return AdminCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.subtext,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: item.iconColor.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: AdaptiveIcon(
                              item.icon,
                              color: item.iconColor,
                              size: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item.value,
                        style: TextStyle(
                          color: item.highlightValue ? item.iconColor : p.text,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          const AdminSectionHeader(
            title: 'Estado del servicio',
            icon: Icons.monitor_heart_outlined,
          ),
          const SizedBox(height: 10),
          AdminCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AdminStatusPill(
                      label: 'Operativo',
                      color: p.success,
                      showDot: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'API y base de datos respondiendo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _MetricMeta(
                        label: 'Uptime',
                        value: '${stats['serverUptime'] ?? '—'}',
                      ),
                      _dividerV(p),
                      _MetricMeta(
                        label: 'Runtime',
                        value: 'Node ${stats['nodeVersion'] ?? '—'}',
                      ),
                      _dividerV(p),
                      _MetricMeta(
                        label: 'Memoria',
                        value: '${stats['memoryUsage'] ?? '—'}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const AdminSectionHeader(
            title: 'Acciones rápidas',
            icon: Icons.bolt_rounded,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.sync_rounded,
                  title: 'Recargar',
                  subtitle: 'Sincronizar',
                  color: p.accent,
                  onTap: onRefresh,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.flag_rounded,
                  title: 'Reportes',
                  subtitle: '$reportsPending pendientes',
                  color: p.warning,
                  onTap: onOpenReports,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.receipt_long_rounded,
                  title: 'Auditoría',
                  subtitle: 'Ver logs',
                  color: p.info,
                  onTap: onOpenLogs,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dividerV(AdminPalette p) => Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        color: p.border,
      );
}

class _KpiItem {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;
  final bool highlightValue;

  const _KpiItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    this.highlightValue = false,
  });
}

class _MetricMeta extends StatelessWidget {
  final String label;
  final String value;
  const _MetricMeta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: p.muted, fontSize: 10.5, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Center(child: AdaptiveIcon(icon, color: color, size: 17)),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.text,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.subtext, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
