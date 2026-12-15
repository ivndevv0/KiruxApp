import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../theme/app_theme.dart';

class PostPublishCelebration extends StatefulWidget {
  final VoidCallback onFinished;
  final Duration duration;

  const PostPublishCelebration({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 3200),
  });

  @override
  State<PostPublishCelebration> createState() => _PostPublishCelebrationState();
}

class _PostPublishCelebrationState extends State<PostPublishCelebration>
    with TickerProviderStateMixin {
  late AnimationController _mainCtrl;
  late AnimationController _tickCtrl;
  late AnimationController _particleCtrl;
  late AnimationController _rippleCtrl;
  late AnimationController _fadeCtrl;

  late List<_Particle> _particles;
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();

    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 120), () {
      HapticFeedback.mediumImpact();
    });

    _mainCtrl = AnimationController(vsync: this, duration: widget.duration);

    _tickCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _particleCtrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: 1.0,
    );

    _initParticles(75);

    _tickCtrl.forward();
    _rippleCtrl.repeat();
    _particleCtrl.forward();
    _mainCtrl.forward();

    final fadeStartTime = widget.duration - const Duration(milliseconds: 600);
    Future.delayed(fadeStartTime, () {
      if (mounted) {
        _fadeCtrl.reverse();
      }
    });

    _mainCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onFinished();
      }
    });
  }

  void _initParticles(int count) {
    final colors = [
      const Color(0xFF6366F1),
      const Color(0xFF8B5CF6),
      const Color(0xFFEC4899),
      const Color(0xFF10B981),
      const Color(0xFFF59E0B),
      const Color(0xFF38BDF8),
      const Color(0xFFF43F5E),
      Colors.white,
    ];

    _particles = List.generate(count, (index) {
      final angle = _random.nextDouble() * 2 * math.pi;
      final speed = 120.0 + _random.nextDouble() * 280.0;
      final size = 4.0 + _random.nextDouble() * 9.0;
      final color = colors[_random.nextInt(colors.length)];
      final rotationSpeed = (_random.nextDouble() - 0.5) * 12.0;
      final particleType = _random.nextInt(3);
      final lifespanRatio = 0.6 + _random.nextDouble() * 0.4;

      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - (_random.nextDouble() * 80),
        size: size,
        color: color,
        rotationSpeed: rotationSpeed,
        type: particleType,
        lifespanRatio: lifespanRatio,
      );
    });
  }

  @override
  void dispose() {
    _mainCtrl.dispose();
    _tickCtrl.dispose();
    _particleCtrl.dispose();
    _rippleCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _dismissNow() {
    HapticFeedback.lightImpact();
    _fadeCtrl.reverse().then((_) {
      if (mounted) widget.onFinished();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return FadeTransition(
      opacity: _fadeCtrl,
      child: GestureDetector(
        onTap: _dismissNow,
        behavior: HitTestBehavior.opaque,
        child: Material(
          color: Colors.transparent,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _particleCtrl,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _ParticlePainter(
                        particles: _particles,
                        progress: _particleCtrl.value,
                      ),
                    );
                  },
                ),
              ),

              AnimatedBuilder(
                animation: _rippleCtrl,
                builder: (context, child) {
                  return CustomPaint(
                    painter: _RipplePainter(
                      progress: _rippleCtrl.value,
                      color: colors.primary,
                    ),
                    size: const Size(260, 260),
                  );
                },
              ),

              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: CurvedAnimation(
                        parent: _tickCtrl,
                        curve: Curves.elasticOut,
                      ),
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colors.primary,
                              colors.secondary,
                              const Color(0xFF10B981),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.6),
                              blurRadius: 36,
                              spreadRadius: 6,
                            ),
                            BoxShadow(
                              color: const Color(0xFF10B981).withValues(alpha: 0.4),
                              blurRadius: 48,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: AnimatedBuilder(
                          animation: _tickCtrl,
                          builder: (context, child) {
                            return CustomPaint(
                              painter: _TickPainter(progress: _tickCtrl.value),
                            );
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _tickCtrl,
                        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
                      ),
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.4),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: _tickCtrl,
                            curve: const Interval(0.3, 1.0, curve: Curves.easeOutCubic),
                          ),
                        ),
                        child: Column(
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) => LinearGradient(
                                colors: [
                                  Colors.white,
                                  colors.primary.withValues(alpha: 0.9),
                                  const Color(0xFF6EE7B7),
                                ],
                              ).createShader(bounds),
                              child: const Text(
                                '¡Publicación enviada!',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AdaptiveIcon(
                                    Icons.notifications_active_rounded,
                                    size: 15,
                                    color: Color(0xFFFBBF24),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Notificando a tus seguidores...',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.95),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Positioned(
                bottom: 36,
                left: 32,
                right: 32,
                child: Column(
                  children: [
                    Text(
                      'Toca en cualquier lugar para continuar',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedBuilder(
                      animation: _mainCtrl,
                      builder: (context, child) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: 1.0 - _mainCtrl.value,
                            minHeight: 3,
                            backgroundColor: Colors.white.withValues(alpha: 0.15),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.primary.withValues(alpha: 0.8),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final double rotationSpeed;
  final int type;
  final double lifespanRatio;

  _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotationSpeed,
    required this.type,
    required this.lifespanRatio,
  });
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _ParticlePainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final gravity = 180.0;

    for (final p in particles) {
      final t = (progress / p.lifespanRatio).clamp(0.0, 1.0);
      if (t <= 0.0 || t >= 1.0) continue;

      final friction = math.pow(0.88, t * 10);
      final x = center.dx + p.vx * t * 1.6 * friction;
      final y = center.dy + (p.vy * t * 1.6 * friction) + (0.5 * gravity * t * t * 2.5);

      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final currentSize = p.size * (1.0 - (t * 0.4));
      final paint = Paint()
        ..color = p.color.withValues(alpha: alpha * p.color.a)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t * math.pi);

      if (p.type == 0) {
        canvas.drawCircle(Offset.zero, currentSize / 2, paint);
      } else if (p.type == 1) {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: currentSize * 1.8,
          height: currentSize * 0.8,
        );
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), paint);
      } else {
        final path = Path()
          ..moveTo(0, -currentSize)
          ..lineTo(currentSize * 0.5, 0)
          ..lineTo(0, currentSize)
          ..lineTo(-currentSize * 0.5, 0)
          ..close();
        canvas.drawPath(path, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _TickPainter extends CustomPainter {
  final double progress;

  _TickPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final p1 = Offset(size.width * 0.28, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.68);
    final p3 = Offset(size.width * 0.72, size.height * 0.38);

    final path = Path();
    path.moveTo(p1.dx, p1.dy);

    if (progress <= 0.4) {
      final t = (progress / 0.4).clamp(0.0, 1.0);
      final current = Offset.lerp(p1, p2, t)!;
      path.lineTo(current.dx, current.dy);
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = ((progress - 0.4) / 0.6).clamp(0.0, 1.0);
      final current = Offset.lerp(p2, p3, t)!;
      path.lineTo(current.dx, current.dy);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TickPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _RipplePainter extends CustomPainter {
  final double progress;
  final Color color;

  _RipplePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    for (int i = 0; i < 2; i++) {
      final p = (progress + (i * 0.5)) % 1.0;
      final radius = 52.0 + (maxRadius - 52.0) * p;
      final alpha = (1.0 - p) * 0.4;

      final paint = Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1.0 - p);

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
