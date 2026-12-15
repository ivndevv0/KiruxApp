import '../admin_theme.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/user/user_model.dart';
import '../../../theme/app_theme.dart';

const _surface = Color(0xFF0D1411);
const _text = Color(0xFFF2F5F3);
const _sub = Color(0xFF8C9A91);

class AdminStatsTab extends StatelessWidget {
  final Map<String, dynamic> stats;
  final UserModel? myProfile;
  final VoidCallback onRefresh;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenLogs;
  const AdminStatsTab(
      {super.key,
      required this.stats,
      required this.myProfile,
      required this.onRefresh,
      required this.onOpenReports,
      required this.onOpenLogs});

  @override
  Widget build(BuildContext context) {
    final role = myProfile?.staffRole ?? StaffRole.mod;

    final cards = [
      {
        'label': 'Usuarios Totales',
        'value': '${stats['users'] ?? 0}',
        'icon': Icons.people_alt_rounded,
        'color': const Color(0xFF007AFF)
      },
      {
        'label': 'Posts Publicados',
        'value': '${stats['posts'] ?? 0}',
        'icon': Icons.article_rounded,
        'color': AppTheme.primaryColor
      },
      {
        'label': 'Comentarios',
        'value': '${stats['comments'] ?? 0}',
        'icon': Icons.chat_bubble_rounded,
        'color': const Color(0xFFA855F7)
      },
      {
        'label': 'Me Gusta (Likes)',
        'value': '${stats['likes'] ?? 0}',
        'icon': Icons.favorite_rounded,
        'color': Colors.redAccent
      },
      {
        'label': 'Usuarios Baneados',
        'value': '${stats['banned'] ?? 0}',
        'icon': Icons.block_rounded,
        'color': Colors.orangeAccent
      },
      {
        'label': 'Reportes pendientes',
        'value': '${stats['reportsPending'] ?? 0}',
        'icon': Icons.flag_rounded,
        'color': Colors.deepOrangeAccent
      },
      {
        'label': 'Activos (24 h)',
        'value': '${stats['activeToday'] ?? 0}',
        'icon': Icons.bolt_rounded,
        'color': const Color(0xFF06B6D4)
      },
      {
        'label': 'Stickers pendientes',
        'value': '${stats['stickersPending'] ?? 0}',
        'icon': Icons.auto_awesome_rounded,
        'color': const Color(0xFFA855F7)
      },
    ];

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      color: AppTheme.primaryColor,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                role.color.withValues(alpha: 0.2),
                _surface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: role.color.withValues(alpha: 0.3)),
          ),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: role.color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: role.color.withValues(alpha: 0.4)),
              ),
              child: Center(
                child: Text(
                  role == StaffRole.owner
                      ? '👑'
                      : role == StaffRole.dev
                          ? '💻'
                          : role == StaffRole.admin
                              ? '⚡'
                              : '🛡️',
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hola, @${myProfile?.username ?? "staff"}',
                      style: const TextStyle(
                          color: _text,
                          fontWeight: FontWeight.w900,
                          fontSize: 16)),
                  const SizedBox(height: 3),
                  Text(
                    role == StaffRole.owner
                        ? 'Acceso Máximo (Owner / CEO)'
                        : role == StaffRole.dev
                            ? 'Acceso Desarrollador (Control Total + Config)'
                            : role == StaffRole.admin
                                ? 'Acceso Administrador (Gestión Comunitaria)'
                                : 'Acceso Moderador (Posts y Reportes)',
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        const AdminSectionHeader(
            title: 'Métricas de la Plataforma',
            icon: Icons.analytics_rounded,
            color: _text),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45),
          itemCount: cards.length,
          itemBuilder: (_, i) {
            final item = cards[i];
            final color = item['color'] as Color;
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(item['label'] as String,
                            style: const TextStyle(
                                color: _sub,
                                fontSize: 11,
                                fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 4),
                      AdaptiveIcon(item['icon'] as IconData, color: color, size: 18),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item['value'] as String,
                      style: TextStyle(
                          color: color,
                          fontSize: 24,
                          fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppTheme.primaryColor.withValues(alpha: 0.28)),
          ),
          child: Row(children: [
            const AdaptiveIcon(Icons.monitor_heart_rounded,
                color: AppTheme.primaryColor, size: 22),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Estado del servicio',
                        style: TextStyle(
                            color: _text, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      'API y base de datos responden · uptime ${stats['serverUptime'] ?? '—'}',
                      style: const TextStyle(color: _sub, fontSize: 11),
                    ),
                    Text(
                      'Node ${stats['nodeVersion'] ?? '—'} · memoria ${stats['memoryUsage'] ?? '—'}',
                      style: const TextStyle(color: _sub, fontSize: 11),
                    ),
                  ]),
            ),
            const AdaptiveIcon(Icons.check_circle_rounded,
                color: AppTheme.primaryColor, size: 18),
          ]),
        ),
        const AdminSectionHeader(
            title: 'Acciones Rápidas de Administración',
            icon: Icons.bolt_rounded,
            color: Color(0xFFFFD700)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickActionCard(
                icon: Icons.sync_rounded,
                title: 'Recargar Datos',
                subtitle: 'Sincronizar métricas',
                color: AppTheme.primaryColor,
                onTap: onRefresh,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.flag_rounded,
                title: 'Reportes',
                subtitle: '${stats['reportsPending'] ?? 0} pendientes',
                color: Colors.deepOrangeAccent,
                onTap: onOpenReports,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.receipt_long_rounded,
                title: 'Auditoría',
                subtitle: 'Ver actividad del staff',
                color: const Color(0xFF007AFF),
                onTap: onOpenLogs,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ]),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdaptiveIcon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(title,
                style: const TextStyle(
                    color: _text, fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(color: _sub, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
