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
          'Descubre publicaciones, fotos, vídeos y encuestas. Cambia entre Para ti, Siguiendo, Anónimos y Populares.',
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            children: [
              Row(
                children: [
                  ClipOval(
                    child: Image.asset(
                      'assets/images/favicon.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Tu primer recorrido por Kirux',
                        style: TextStyle(
                            color: colors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                  ),
                  TextButton(
                    onPressed: _finish,
                    child: Text('Omitir',
                        style: TextStyle(
                            color: colors.subtext,
                            fontWeight: FontWeight.w600)),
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
              const SizedBox(height: 12),
              Row(
                children: List.generate(
                  _steps.length,
                  (index) => Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 3,
                      margin: EdgeInsets.only(
                          right: index == _steps.length - 1 ? 0 : 6),
                      color: index <= _page ? colors.primary : colors.border,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _next,
                  icon: AdaptiveIcon(
                      isLast ? Icons.check_rounded : Icons.arrow_forward_rounded),
                  label: Text(isLast ? 'Empezar a usar Kirux' : 'Siguiente'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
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
    );
  }

  Widget _buildStep(AppColors colors, _FeatureTourStep step, int index) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border),
            ),
            child: AdaptiveIcon(step.icon, size: 34, color: colors.primary),
          ),
          const SizedBox(height: 22),
          Text(step.detail.toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 0.6)),
          const SizedBox(height: 10),
          Text(step.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: colors.text,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3)),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Text(step.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: colors.subtext,
                    fontSize: 14,
                    height: 1.45,
                    fontWeight: FontWeight.w400)),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.card,
              border: Border.all(color: colors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveIcon(Icons.touch_app_rounded,
                    color: colors.primary, size: 17),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(_quickHint(index),
                      style: TextStyle(
                          color: colors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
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
