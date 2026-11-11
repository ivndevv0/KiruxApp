import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/theme/seasonal_service.dart';

class SeasonalParticlesOverlay extends StatefulWidget {
  final Widget child;
  final SeasonalEvent? customEvent;
  final bool enableBadge;

  const SeasonalParticlesOverlay({
    super.key,
    required this.child,
    this.customEvent,
    this.enableBadge = true,
  });

  @override
  State<SeasonalParticlesOverlay> createState() => _SeasonalParticlesOverlayState();
}

class _SeasonalParticlesOverlayState extends State<SeasonalParticlesOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_Particle> _particles = [];
  final math.Random _random = math.Random();
  late SeasonalEvent _event;

  static const int _kMaxParticles = 16;

  @override
  void initState() {
    super.initState();
    _event = widget.customEvent ?? SeasonalService.getCurrentEvent();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _initParticles();
  }

  @override
  void didUpdateWidget(covariant SeasonalParticlesOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customEvent != null && widget.customEvent != oldWidget.customEvent) {
      _event = widget.customEvent!;
      _initParticles();
    }
  }

  void _initParticles() {
    _particles.clear();
    for (int i = 0; i < _kMaxParticles; i++) {
      _particles.add(_Particle.random(_random, _event.type));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!SeasonalService.isEnabled) {
      return widget.child;
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SeasonalParticlePainter(
                      particles: _particles,
                      progress: _controller.value,
                      event: _event,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Particle {
  double x;
  double y;
  double speed;
  double size;
  double angle;
  double swaySpeed;
  double opacity;
  Color color;

  _Particle({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.angle,
    required this.swaySpeed,
    required this.opacity,
    required this.color,
  });

  factory _Particle.random(math.Random random, SeasonalThemeType type) {
    final x = random.nextDouble();
    final y = random.nextDouble();
    double speed = 0.08 + random.nextDouble() * 0.12;
    double size = 3.0 + random.nextDouble() * 4.0;
    double angle = random.nextDouble() * math.pi * 2;
    double swaySpeed = 1.0 + random.nextDouble() * 2.0;
    double opacity = 0.35 + random.nextDouble() * 0.45;
    Color color;

    switch (type) {
      case SeasonalThemeType.winter:
      case SeasonalThemeType.christmas:
        color = Colors.white;
        size = 2.5 + random.nextDouble() * 3.5;
        speed = 0.05 + random.nextDouble() * 0.08;
        break;
      case SeasonalThemeType.spring:
      case SeasonalThemeType.mothersDay:
        final pinks = [
          const Color(0xFFFFB2D9),
          const Color(0xFFFF80AB),
          const Color(0xFFFFC1E3),
          const Color(0xFFF8BBD0),
        ];
        color = pinks[random.nextInt(pinks.length)];
        size = 4.0 + random.nextDouble() * 4.5;
        speed = 0.06 + random.nextDouble() * 0.09;
        break;
      case SeasonalThemeType.autumn:
        final autumns = [
          const Color(0xFFFF9800),
          const Color(0xFFFF5722),
          const Color(0xFFFFB300),
          const Color(0xFFD84315),
        ];
        color = autumns[random.nextInt(autumns.length)];
        size = 5.0 + random.nextDouble() * 4.0;
        speed = 0.07 + random.nextDouble() * 0.1;
        break;
      case SeasonalThemeType.summer:
        final warm = [
          const Color(0xFFFFD54F),
          const Color(0xFFFFCA28),
          const Color(0xFFFFE082),
          const Color(0xFF81D4FA),
        ];
        color = warm[random.nextInt(warm.length)];
        size = 2.0 + random.nextDouble() * 3.5;
        speed = 0.03 + random.nextDouble() * 0.05;
        break;
      case SeasonalThemeType.valentines:
        final reds = [
          const Color(0xFFFF4081),
          const Color(0xFFF48FB1),
          const Color(0xFFFF80AB),
          const Color(0xFFE91E63),
        ];
        color = reds[random.nextInt(reds.length)];
        size = 5.0 + random.nextDouble() * 4.0;
        speed = 0.04 + random.nextDouble() * 0.06;
        break;
      case SeasonalThemeType.halloween:
      case SeasonalThemeType.dayOfDead:
        final festive = [
          const Color(0xFFFF9800),
          const Color(0xFFBA68C8),
          const Color(0xFFFFB74D),
          const Color(0xFF9C27B0),
        ];
        color = festive[random.nextInt(festive.length)];
        size = 4.0 + random.nextDouble() * 4.0;
        speed = 0.05 + random.nextDouble() * 0.08;
        break;
      case SeasonalThemeType.newYear:
      case SeasonalThemeType.fathersDay:
      default:
        final confetti = [
          const Color(0xFFFFD700),
          const Color(0xFF00E5FF),
          const Color(0xFFFF4081),
          const Color(0xFF76FF03),
        ];
        color = confetti[random.nextInt(confetti.length)];
        size = 3.5 + random.nextDouble() * 3.5;
        speed = 0.08 + random.nextDouble() * 0.12;
        break;
    }

    return _Particle(
      x: x,
      y: y,
      speed: speed,
      size: size,
      angle: angle,
      swaySpeed: swaySpeed,
      opacity: opacity,
      color: color,
    );
  }
}

class _SeasonalParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  final SeasonalEvent event;

  _SeasonalParticlePainter({
    required this.particles,
    required this.progress,
    required this.event,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      double currentY;
      double currentX;

      if (event.type == SeasonalThemeType.summer || event.type == SeasonalThemeType.valentines) {
        currentY = (p.y - (progress * p.speed * 8)) % 1.0;
        if (currentY < 0) currentY += 1.0;
        currentX = (p.x + math.sin(progress * math.pi * 2 * p.swaySpeed + p.angle) * 0.04) % 1.0;
      } else {
        currentY = (p.y + (progress * p.speed * 8)) % 1.0;
        currentX = (p.x + math.sin(progress * math.pi * 2 * p.swaySpeed + p.angle) * 0.05) % 1.0;
      }

      if (currentX < 0) currentX += 1.0;

      final px = currentX * size.width;
      final py = currentY * size.height;

      final dynamicOpacity = (p.opacity * (0.8 + 0.2 * math.sin(progress * math.pi * 4 + p.angle)))
          .clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: dynamicOpacity);

      switch (event.type) {
        case SeasonalThemeType.winter:
        case SeasonalThemeType.christmas:
          canvas.drawCircle(Offset(px, py), p.size * 0.5, paint);
          break;

        case SeasonalThemeType.spring:
        case SeasonalThemeType.mothersDay:
          canvas.save();
          canvas.translate(px, py);
          canvas.rotate(progress * math.pi * 2 + p.angle);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
            paint,
          );
          canvas.restore();
          break;

        case SeasonalThemeType.autumn:
          canvas.save();
          canvas.translate(px, py);
          canvas.rotate(progress * math.pi * 3 + p.angle);
          final path = Path()
            ..moveTo(0, -p.size * 0.6)
            ..lineTo(p.size * 0.5, 0)
            ..lineTo(0, p.size * 0.6)
            ..lineTo(-p.size * 0.5, 0)
            ..close();
          canvas.drawPath(path, paint);
          canvas.restore();
          break;

        case SeasonalThemeType.valentines:
          canvas.save();
          canvas.translate(px, py);
          canvas.rotate(math.sin(progress * math.pi * 2 + p.angle) * 0.2);
          _drawHeart(canvas, p.size * 0.6, paint);
          canvas.restore();
          break;

        case SeasonalThemeType.summer:
          paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
          canvas.drawCircle(Offset(px, py), p.size * 0.6, paint);
          paint.maskFilter = null;
          paint.color = Colors.white.withValues(alpha: dynamicOpacity * 0.9);
          canvas.drawCircle(Offset(px, py), p.size * 0.25, paint);
          break;

        case SeasonalThemeType.halloween:
        case SeasonalThemeType.dayOfDead:
        case SeasonalThemeType.newYear:
        case SeasonalThemeType.fathersDay:
        default:
          canvas.save();
          canvas.translate(px, py);
          canvas.rotate(progress * math.pi * 4 + p.angle);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.size * 0.8, height: p.size * 0.5),
            paint,
          );
          canvas.restore();
          break;
      }
    }
  }

  void _drawHeart(Canvas canvas, double size, Paint paint) {
    final path = Path();
    path.moveTo(0, size * 0.3);
    path.cubicTo(-size * 0.8, -size * 0.5, -size * 0.8, size * 0.7, 0, size * 1.1);
    path.cubicTo(size * 0.8, size * 0.7, size * 0.8, -size * 0.5, 0, size * 0.3);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SeasonalParticlePainter oldDelegate) {
    return true;
  }
}
