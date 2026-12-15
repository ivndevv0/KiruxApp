import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../theme/app_theme.dart';

class FeatureTourScreen extends StatefulWidget {
  const FeatureTourScreen({super.key});

  @override
  State<FeatureTourScreen> createState() => _FeatureTourScreenState();
}

class _FeatureTourScreenState extends State<FeatureTourScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  static const _steps = <_FeatureTourStep>[
    _FeatureTourStep(
      icon: Icons.dynamic_feed_rounded,
      title: 'Tu feed',
      description:
          'Descubre publicaciones, fotos, vídeos y encuestas. Cambia entre Para ti, Siguiendo, Recientes y Populares.',
      detail: 'Inicio',
    ),
    _FeatureTourStep(
      icon: Icons.forum_rounded,
      title: 'Mensajes',
      description:
          'Habla por privado, comparte contenido y continúa tus conversaciones y grupos desde un mismo lugar.',
      detail: 'Mensajes directos y grupos',
    ),
    _FeatureTourStep(
      icon: Icons.groups_rounded,
      title: 'Comunidades',
      description:
          'Encuentra gente con tus intereses, publica en una comunidad y participa en sus miembros, noticias o chat.',
      detail: 'Comunidades',
    ),
    _FeatureTourStep(
      icon: Icons.person_rounded,
      title: 'Tu perfil',
      description:
          'Personaliza tu perfil, mira tus publicaciones e insignias y entra en tus ajustes.',
      detail: 'Perfil',
    ),
    _FeatureTourStep(
      icon: Icons.lightbulb_rounded,
      title: 'Tus sugerencias',
      description:
          'Propón ideas para mejorar Kirux y vota las sugerencias de otras personas. No puedes votar la tuya.',
      detail: 'Está dentro del perfil',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish() => Navigator.of(context).pop(true);

  void _next() {
    if (_page == _steps.length - 1) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLast = _page == _steps.length - 1;
    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        children: [
          Positioned(
            top: -90,
            right: -85,
            child: _glow(colors.primary.withValues(alpha: 0.18), 270),
          ),
          Positioned(
            bottom: 35,
            left: -120,
            child: _glow(colors.primary.withValues(alpha: 0.1), 260),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.28),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: AdaptiveIcon(Icons.auto_awesome_rounded,
                            color: colors.onPrimary, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Tu primer recorrido por Kirux',
                            style: TextStyle(
                                color: colors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                      ),
                      TextButton(
                        onPressed: _finish,
                        child: Text('Omitir',
                            style: TextStyle(
                                color: colors.subtext,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _steps.length,
                      onPageChanged: (value) => setState(() => _page = value),
                      itemBuilder: (context, index) =>
                          _buildStep(colors, _steps[index], index),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: List.generate(
                      _steps.length,
                      (index) => Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          height: 5,
                          margin: EdgeInsets.only(
                              right: index == _steps.length - 1 ? 0 : 7),
                          decoration: BoxDecoration(
                            color:
                                index <= _page ? colors.primary : colors.border,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _next,
                      icon: AdaptiveIcon(isLast
                          ? Icons.check_rounded
                          : Icons.arrow_forward_rounded),
                      label:
                          Text(isLast ? 'Empezar a usar Kirux' : 'Siguiente'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        textStyle: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Paso ${_page + 1} de ${_steps.length}',
                      style: TextStyle(color: colors.subtext, fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(AppColors colors, _FeatureTourStep step, int index) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 14),
          Container(
            width: 178,
            height: 178,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  colors.primary.withValues(alpha: 0.26),
                  colors.primary.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                  color: colors.primary.withValues(alpha: 0.32), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.12),
                  blurRadius: 32,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.34),
                      blurRadius: 26,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: AdaptiveIcon(step.icon, size: 58, color: colors.onPrimary),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(step.detail.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.8)),
          ),
          const SizedBox(height: 14),
          Text(step.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: colors.text,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5)),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Text(step.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: colors.subtext,
                    fontSize: 16,
                    height: 1.55,
                    fontWeight: FontWeight.w500)),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: colors.card,
              border: Border.all(color: colors.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveIcon(Icons.touch_app_rounded, color: colors.primary, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(_quickHint(index),
                      style: TextStyle(
                          color: colors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _quickHint(int index) {
    switch (index) {
      case 0:
        return 'El primer botón de la barra inferior';
      case 1:
        return 'Abre tus chats desde la barra inferior';
      case 2:
        return 'Encuéntralas en la barra inferior';
      case 3:
        return 'Tu espacio personal está al final de la barra';
      default:
        return 'Entra en tu perfil y toca Sugerencias';
    }
  }

  Widget _glow(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: color, blurRadius: size / 2)],
        ),
      );
}

class _FeatureTourStep {
  final IconData icon;
  final String title;
  final String description;
  final String detail;

  const _FeatureTourStep({
    required this.icon,
    required this.title,
    required this.description,
    required this.detail,
  });
}
