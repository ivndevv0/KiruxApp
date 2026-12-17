import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../utils/url_helper.dart';
import '../home/home_screen.dart';

class MaintenanceScreen extends StatefulWidget {
  final String message;
  const MaintenanceScreen({super.key, required this.message});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen>
    with TickerProviderStateMixin {
  late final AnimationController _mainAnimCtrl;
  late final AnimationController _reactorSpinCtrl;
  late final AnimationController _innerSpinCtrl;
  late final AnimationController _rippleCtrl;
  late final AnimationController _particleCtrl;
  late final AnimationController _pulseCtrl;

  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  bool _isAdmin = false;

  final List<_Particle> _particles = List.generate(45, (index) => _Particle.random());

  @override
  void initState() {
    super.initState();

    _mainAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fadeAnim = CurvedAnimation(parent: _mainAnimCtrl, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _mainAnimCtrl, curve: Curves.easeOutBack),
    );

    _reactorSpinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    _innerSpinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _particleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _mainAnimCtrl.forward();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    try {
      final auth = AuthService.instance;
      if (auth != null && auth.canBypassMaintenance) {
        if (mounted) {
          setState(() => _isAdmin = true);
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        }
        return;
      }
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) return;
      final profile = await ApiService.getProfile(uid);
      final canBypass = profile.canBypassMaintenance ||
          profile.isMod ||
          profile.isDev ||
          profile.isCeo ||
          profile.isAdmin ||
          profile.isStaff;
      if (mounted && canBypass) {
        setState(() => _isAdmin = true);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _mainAnimCtrl.dispose();
    _reactorSpinCtrl.dispose();
    _innerSpinCtrl.dispose();
    _rippleCtrl.dispose();
    _particleCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF06080D),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _particleCtrl,
              builder: (context, _) {
                return CustomPaint(
                  painter: _CyberParticlePainter(
                    particles: _particles,
                    progress: _particleCtrl.value,
                  ),
                );
              },
            ),
          ),

          Positioned(
            top: -size.width * 0.35,
            left: -size.width * 0.25,
            child: Container(
              width: size.width * 1.5,
              height: size.width * 1.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFF9100).withValues(alpha: 0.16),
                    const Color(0xFF5865F2).withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: Listenable.merge([
                            _reactorSpinCtrl,
                            _innerSpinCtrl,
                            _rippleCtrl,
                            _pulseCtrl,
                          ]),
                          builder: (context, _) {
                            return _HolographicCore(
                              outerSpin: _reactorSpinCtrl.value,
                              innerSpin: _innerSpinCtrl.value,
                              rippleProgress: _rippleCtrl.value,
                              pulseScale: 0.95 + (_pulseCtrl.value * 0.08),
                              isAdminUnlocked: _isAdmin,
                            );
                          },
                        ),

                        const SizedBox(height: 36),

                        Text(
                          'KIRUX',
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 10,
                            foreground: Paint()
                              ..shader = const LinearGradient(
                                colors: [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFFFD180),
                                  Color(0xFFFF9100),
                                  Color(0xFFFF6D00),
                                ],
                              ).createShader(const Rect.fromLTWH(0, 0, 220, 80)),
                          ),
                        ),

                        const SizedBox(height: 14),

                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFFFF9100).withValues(alpha: 0.25),
                                const Color(0xFFFF6D00).withValues(alpha: 0.12),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: const Color(0xFFFF9100).withValues(alpha: 0.55),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF9100).withValues(alpha: 0.25),
                                blurRadius: 18,
                                spreadRadius: -2,
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _StatusBlinkingDot(color: Color(0xFFFF9100)),
                              SizedBox(width: 8),
                              Text(
                                'MANTENIMIENTO EN CURSO',
                                style: TextStyle(
                                  color: Color(0xFFFFB74D),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  letterSpacing: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            widget.message.isNotEmpty
                                ? widget.message
                                : 'Estamos realizando mejoras técnicas en la plataforma.\nVolveremos a estar disponibles en breve.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 14.5,
                              height: 1.6,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF5865F2), Color(0xFF4752C4)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF5865F2).withValues(alpha: 0.4),
                                blurRadius: 22,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => UrlHelper.launchDiscord(),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AdaptiveIcon(Icons.discord, color: Colors.white, size: 24),
                                    SizedBox(width: 10),
                                    Text(
                                      'Unirse al Discord Oficial',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        if (_isAdmin) ...[
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFF00C853).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF00C853).withValues(alpha: 0.5),
                              ),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                                  );
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AdaptiveIcon(Icons.admin_panel_settings_rounded,
                                          color: Color(0xFF00C853), size: 20),
                                      SizedBox(width: 8),
                                      Text(
                                        'Entrar con Acceso de Administrador',
                                        style: TextStyle(
                                          color: Color(0xFF00C853),
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 36),

                        Text(
                          'Kirux Network · 2026',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.25),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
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

class _HolographicCore extends StatelessWidget {
  final double outerSpin;
  final double innerSpin;
  final double rippleProgress;
  final double pulseScale;
  final bool isAdminUnlocked;

  const _HolographicCore({
    required this.outerSpin,
    required this.innerSpin,
    required this.rippleProgress,
    required this.pulseScale,
    required this.isAdminUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = isAdminUnlocked ? const Color(0xFF00E676) : const Color(0xFFFF9100);
    final secondaryColor = isAdminUnlocked ? const Color(0xFF69F0AE) : const Color(0xFFFFD180);

    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(220, 220),
            painter: _EnergyRipplePainter(
              progress: rippleProgress,
              color: primaryColor,
            ),
          ),

          Transform.rotate(
            angle: outerSpin * 2 * math.pi,
            child: CustomPaint(
              size: const Size(190, 190),
              painter: _TechOrbitRingPainter(color: primaryColor),
            ),
          ),

          Transform.rotate(
            angle: -innerSpin * 2 * math.pi,
            child: CustomPaint(
              size: const Size(145, 145),
              painter: _TechGearPainter(color: secondaryColor),
            ),
          ),

          Transform.scale(
            scale: pulseScale,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: isAdminUnlocked
                      ? [const Color(0xFF00E676), const Color(0xFF004D20)]
                      : [const Color(0xFFFFAB40), const Color(0xFFE65100), const Color(0xFF3E1200)],
                  center: const Alignment(-0.25, -0.25),
                ),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.6),
                    blurRadius: 32,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: Center(
                child: AdaptiveIcon(
                  isAdminUnlocked ? Icons.verified_user_rounded : Icons.precision_manufacturing_rounded,
                  color: Colors.white,
                  size: 42,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBlinkingDot extends StatefulWidget {
  final Color color;
  const _StatusBlinkingDot({required this.color});

  @override
  State<_StatusBlinkingDot> createState() => _StatusBlinkingDotState();
}

class _StatusBlinkingDotState extends State<_StatusBlinkingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dotCtrl;

  @override
  void initState() {
    super.initState();
    _dotCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _dotCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _dotCtrl,
      builder: (context, _) {
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.3 + (_dotCtrl.value * 0.7)),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.85 * _dotCtrl.value),
                blurRadius: 8,
                spreadRadius: 2,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Particle {
  double x;
  double y;
  double radius;
  double speed;
  double opacity;

  _Particle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.opacity,
  });

  factory _Particle.random() {
    final rnd = math.Random();
    return _Particle(
      x: rnd.nextDouble(),
      y: rnd.nextDouble(),
      radius: 1.0 + rnd.nextDouble() * 2.5,
      speed: 0.04 + rnd.nextDouble() * 0.08,
      opacity: 0.15 + rnd.nextDouble() * 0.55,
    );
  }
}

class _CyberParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _CyberParticlePainter({
    required this.particles,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55;

    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];
      final currentY = (p.y + (progress * p.speed)) % 1.0;
      final offset = Offset(p.x * size.width, currentY * size.height);

      paint.color = const Color(0xFFFF9100).withValues(alpha: p.opacity);
      canvas.drawCircle(offset, p.radius, paint);

      for (int j = i + 1; j < particles.length; j++) {
        final p2 = particles[j];
        final currentY2 = (p2.y + (progress * p2.speed)) % 1.0;
        final offset2 = Offset(p2.x * size.width, currentY2 * size.height);
        final dist = (offset - offset2).distance;

        if (dist < 70) {
          linePaint.color = const Color(0xFFFF9100)
              .withValues(alpha: (1.0 - (dist / 70.0)) * 0.25);
          canvas.drawLine(offset, offset2, linePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CyberParticlePainter oldDelegate) => true;
}

class _EnergyRipplePainter extends CustomPainter {
  final double progress;
  final Color color;

  _EnergyRipplePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2 - 2;

    for (int i = 0; i < 3; i++) {
      final waveProgress = (progress + (i * 0.33)) % 1.0;
      final currentRadius = 45 + (waveProgress * (maxRadius - 45));
      final opacity = (1.0 - waveProgress).clamp(0.0, 1.0) * 0.35;

      final wavePaint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;

      canvas.drawCircle(center, currentRadius, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EnergyRipplePainter oldDelegate) => true;
}

class _TechOrbitRingPainter extends CustomPainter {
  final Color color;
  _TechOrbitRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    const count = 12;
    const sweep = (2 * math.pi) / count;

    for (int i = 0; i < count; i++) {
      if (i % 2 == 0) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          i * sweep,
          sweep * 0.75,
          false,
          paint,
        );

        final dotAngle = (i * sweep) + (sweep * 0.75);
        final dotPos = Offset(
          center.dx + radius * math.cos(dotAngle),
          center.dy + radius * math.sin(dotAngle),
        );
        canvas.drawCircle(dotPos, 2.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TechOrbitRingPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TechGearPainter extends CustomPainter {
  final Color color;
  _TechGearPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    const count = 8;
    const sweep = (2 * math.pi) / count;

    for (int i = 0; i < count; i++) {
      final angle = i * sweep;
      final p1 = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + (radius - 10) * math.cos(angle),
        center.dy + (radius - 10) * math.sin(angle),
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TechGearPainter oldDelegate) =>
      oldDelegate.color != color;
}
