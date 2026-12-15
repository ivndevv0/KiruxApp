import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/streak/activity_streak_service.dart';
import '../../theme/app_theme.dart';

class ActivityStreakWidget extends StatelessWidget {
  final bool compact;
  const ActivityStreakWidget({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final service = ActivityStreakService.instance;

    return ValueListenableBuilder<int>(
      valueListenable: service.streak,
      builder: (context, streakCount, _) {
        return ValueListenableBuilder<int>(
          valueListenable: service.todaySeconds,
          builder: (context, seconds, _) {
            return ValueListenableBuilder<bool>(
              valueListenable: service.isCompletedToday,
              builder: (context, completed, _) {
                final minutes = (seconds / 60).floor().clamp(0, 10);
                final progress = (seconds / 600.0).clamp(0.0, 1.0);

                if (compact) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _showStreakDetailsSheet(context, colors, streakCount, seconds, completed),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: completed
                            ? const LinearGradient(colors: [Color(0xFFFF5722), Color(0xFFFF9800)])
                            : LinearGradient(colors: [colors.cardElevated, colors.cardElevated]),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: completed ? const Color(0xFFFF9800) : colors.border.withValues(alpha: 0.5),
                        ),
                        boxShadow: completed
                            ? [
                                BoxShadow(
                                  color: const Color(0xFFFF5722).withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                )
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '🔥 $streakCount',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: completed ? Colors.white : colors.text,
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 2.2,
                              backgroundColor: (completed ? Colors.white : colors.text).withValues(alpha: 0.2),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                completed ? Colors.white : const Color(0xFFFF9800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _showStreakDetailsSheet(context, colors, streakCount, seconds, completed),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: completed
                            ? [const Color(0xFF1E1005), const Color(0xFF2D1606)]
                            : [colors.cardElevated, colors.cardElevated],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: completed ? const Color(0xFFFF7043).withValues(alpha: 0.6) : colors.border,
                        width: 1.2,
                      ),
                      boxShadow: completed
                          ? [
                              BoxShadow(
                                color: const Color(0xFFFF5722).withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              )
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Text('🔥', style: TextStyle(fontSize: 22)),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$streakCount ${streakCount == 1 ? "día" : "días"} de racha',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: colors.text,
                                      ),
                                    ),
                                    Text(
                                      completed ? '¡Meta de hoy completada!' : '$minutes de 10 min hoy',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: completed ? const Color(0xFFFF9800) : colors.subtext,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            AdaptiveIcon(Icons.chevron_right_rounded, color: colors.subtext),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: colors.border.withValues(alpha: 0.4),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              completed ? const Color(0xFFFF5722) : const Color(0xFFFF9800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showStreakDetailsSheet(
    BuildContext context,
    AppColors colors,
    int streakCount,
    int seconds,
    bool completed,
  ) {
    final minutes = (seconds / 60).floor().clamp(0, 10);
    final hoursRem = ActivityStreakService.instance.hoursRemaining42h.value;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: colors.border),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFF5722).withValues(alpha: 0.15),
                  border: Border.all(color: const Color(0xFFFF5722).withValues(alpha: 0.4)),
                ),
                alignment: Alignment.center,
                child: const Text('🔥', style: TextStyle(fontSize: 34)),
              ),
              const SizedBox(height: 14),
              Text(
                '$streakCount ${streakCount == 1 ? "día" : "días"} de racha activa',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                completed
                    ? '¡Has asegurado tu racha para el día de hoy!'
                    : 'Usa Kirux al menos 10 minutos al día para continuar tu racha.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: colors.subtext),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.cardElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tiempo hoy:', style: TextStyle(color: colors.subtext, fontSize: 13)),
                        Text(
                          '$minutes min / 10 min',
                          style: TextStyle(
                            color: completed ? const Color(0xFF00C853) : colors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Regla de pérdida:', style: TextStyle(color: colors.subtext, fontSize: 13)),
                        const Text(
                          'Si faltas por 42h, se pierde',
                          style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ],
                    ),
                    if (hoursRem < 42 && hoursRem > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Tiempo antes de expirar:', style: TextStyle(color: colors.subtext, fontSize: 13)),
                          Text(
                            '${hoursRem.toStringAsFixed(1)} horas restantes',
                            style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.w800, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5722),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('¡Entendido!', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
