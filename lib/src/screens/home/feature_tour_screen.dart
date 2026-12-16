import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:kirux/src/widgets/common/liquid_glass.dart';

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
      eyebrow: 'Inicio',
      title: 'Tu feed al instante',
      description:
          'Descubre publicaciones, fotos, vídeos y encuestas. Alterna entre Para ti, Siguiendo, Anónimos y Populares.',
      highlights: ['Para ti', 'Siguiendo', 'Populares'],
      hint: 'Primer botón de la barra inferior',
    ),
    _FeatureTourStep(
      icon: Icons.forum_rounded,
      eyebrow: 'Mensajes',
      title: 'Conversaciones sin fricción',
      description:
          'Habla por privado, comparte publicaciones y mantén todos tus chats y grupos organizados en un solo lugar.',
      highlights: ['Chats privados', 'Grupos', 'Notas de voz'],
      hint: 'Abre tus chats desde la barra inferior',
    ),
    _FeatureTourStep(
      icon: Icons.groups_rounded,
      eyebrow: 'Comunidades',
      title: 'Gente con tus intereses',
      description:
          'Únete a espacios temáticos, publica dentro de cada comunidad y participa en sus noticias o chat.',
      highlights: ['Temas', 'Noticias', 'Chat grupal'],
      hint: 'Explóralas desde la barra inferior',
    ),
    _FeatureTourStep(
      icon: Icons.person_rounded,
      eyebrow: 'Perfil',
      title: 'Tu espacio personal',
      description:
          'Personaliza tu portada, muestra tus publicaciones e insignias y controla todos tus ajustes de privacidad.',
      highlights: ['Insignias', 'Guardados', 'Ajustes'],
      hint: 'Al final de la barra inferior',
    ),
    _FeatureTourStep(
      icon: Icons.lightbulb_rounded,
      eyebrow: 'Sugerencias',
      title: 'Mejora Kirux con nosotros',
      description:
          'Propón ideas nuevas para la app y vota las sugerencias de otras personas de la comunidad.',
      highlights: ['Proponer ideas', 'Votar mejoras'],
      hint: 'Entra en tu perfil y toca Sugerencias',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(true);
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_page == _steps.length - 1) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  void _previous() {
    if (_page == 0) return;
    HapticFeedback.selectionClick();
    _pageController.previousPage(
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLast = _page == _steps.length - 1;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: colors.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/images/favicon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Recorrido rápido',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _finish,
                    style: TextButton.styleFrom(
                      foregroundColor: colors.subtext,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: const Text(
                      'Omitir',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                itemCount: _steps.length,
                onPageChanged: (value) => setState(() => _page = value),
                itemBuilder: (context, index) => _AnimatedTourPage(
                  controller: _pageController,
                  index: index,
                  child: _buildStep(colors, _steps[index]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_steps.length, (index) {
                      final active = index == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 3.5),
                        width: active ? 24 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active ? colors.primary : colors.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: _page > 0
                            ? Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: OutlinedButton(
                                    onPressed: _previous,
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      backgroundColor: colors.card,
                                      side: BorderSide(color: colors.border),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: AdaptiveIcon(
                                      Icons.arrow_back_ios_new_rounded,
                                      size: 17,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: _next,
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Row(
                                key: ValueKey(isLast),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    isLast ? 'Empezar en Kirux' : 'Siguiente',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  AdaptiveIcon(
                                    isLast
                                        ? Icons.check_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(AppColors colors, _FeatureTourStep step) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LiquidGlassSurface(
                borderRadius: 32,
                useNativeGlass: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 34,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.22),
                        ),
                      ),
                      child: AdaptiveIcon(
                        step.icon,
                        size: 34,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: step.highlights
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: colors.cardElevated,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: colors.border),
                              ),
                              child: Text(
                                tag,
                                style: TextStyle(
                                  color: colors.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(
                step.eyebrow.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                step.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                step.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.subtext,
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 22),
              LiquidGlassPill(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AdaptiveIcon(
                      Icons.touch_app_rounded,
                      color: colors.primary,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        step.hint,
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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

class _AnimatedTourPage extends StatelessWidget {
  const _AnimatedTourPage({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        double page = index.toDouble();
        if (controller.hasClients && controller.position.hasContentDimensions) {
          page = controller.page ?? index.toDouble();
        }
        final delta = (page - index).clamp(-1.0, 1.0);
        final distance = delta.abs();
        final opacity = (1 - distance * 1.1).clamp(0.0, 1.0);
        final scale = 1 - distance * 0.04;
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(delta * 24, 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

class _FeatureTourStep {
  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final List<String> highlights;
  final String hint;

  const _FeatureTourStep({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.highlights,
    required this.hint,
  });
}
