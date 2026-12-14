import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class LegalSection {
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  const LegalSection(this.title, this.body, this.icon, this.color);
}

class _SectionBody extends StatefulWidget {
  final String body;
  final TextStyle style;
  final Color linkColor;

  const _SectionBody({
    required this.body,
    required this.style,
    required this.linkColor,
  });

  @override
  State<_SectionBody> createState() => _SectionBodyState();
}

class _SectionBodyState extends State<_SectionBody> {
  static final RegExp _linkRegex =
      RegExp(r'(https?://[^\s)]+|www\.[^\s)]+|[\w.+-]+@[\w-]+\.[\w.-]+)', caseSensitive: false);

  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _handleLink(String target) async {
    final isEmail = target.contains('@') && !target.startsWith('http');
    if (isEmail) {
      Clipboard.setData(ClipboardData(text: target));
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(SnackBar(
        content: Text('Correo copiado: $target'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
    } else {
      var url = target;
      if (url.startsWith('www.')) url = 'https://$url';
      final opened = await UrlHelper.openUrl(url);
      if (!opened && mounted) {
        Clipboard.setData(ClipboardData(text: url));
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(SnackBar(
          content: Text('Enlace copiado: $url'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  InlineSpan _parseLine(String line) {
    final spans = <InlineSpan>[];
    var lastEnd = 0;
    for (final match in _linkRegex.allMatches(line)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: line.substring(lastEnd, match.start)));
      }
      final target = match.group(0)!;
      final recognizer = TapGestureRecognizer()..onTap = () => _handleLink(target);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
        text: target,
        style: TextStyle(
          color: widget.linkColor,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
          decorationColor: widget.linkColor.withValues(alpha: 0.4),
        ),
        recognizer: recognizer,
      ));
      lastEnd = match.end;
    }
    if (lastEnd < line.length) {
      spans.add(TextSpan(text: line.substring(lastEnd)));
    }
    return TextSpan(style: widget.style, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final blocks = widget.body.split('\n\n');
    final children = <Widget>[];

    for (var b = 0; b < blocks.length; b++) {
      final lines =
          blocks[b].split('\n').where((l) => l.trim().isNotEmpty).toList();
      for (final line in lines) {
        final trimmed = line.trimLeft();
        final isBullet = trimmed.startsWith('• ');
        if (isBullet) {
          final content = trimmed.substring(2);
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 10),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: widget.linkColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(child: Text.rich(_parseLine(content))),
              ],
            ),
          ));
        } else {
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(_parseLine(line)),
          ));
        }
      }
      if (b != blocks.length - 1) {
        children.add(const SizedBox(height: 6));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class LegalScreen extends StatefulWidget {
  final String title;
  final List<LegalSection> sections;
  final IconData icon;

  const LegalScreen({
    super.key,
    required this.title,
    required this.sections,
    this.icon = Icons.gavel_rounded,
  });

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  late final List<ExpansibleController> _controllers = List.generate(
    widget.sections.length,
    (_) => ExpansibleController(),
  );

  final Set<int> _expanded = {0};
  String _query = '';
  bool _searchOpen = false;
  bool _showScrollTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final shouldShow = _scrollController.offset > 400;
    if (shouldShow != _showScrollTop) {
      setState(() => _showScrollTop = shouldShow);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<int> get _visibleIndices {
    if (_query.trim().isEmpty) {
      return List.generate(widget.sections.length, (i) => i);
    }
    final q = _query.trim().toLowerCase();
    final result = <int>[];
    for (var i = 0; i < widget.sections.length; i++) {
      final s = widget.sections[i];
      if (s.title.toLowerCase().contains(q) || s.body.toLowerCase().contains(q)) {
        result.add(i);
      }
    }
    return result;
  }

  int get _wordCount => widget.sections
      .fold(0, (sum, s) => sum + s.body.split(RegExp(r'\s+')).length);

  void _expandAll() {
    for (final i in _visibleIndices) {
      _controllers[i].expand();
    }
  }

  void _collapseAll() {
    for (final i in _visibleIndices) {
      _controllers[i].collapse();
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  void _copySection(LegalSection s) {
    Clipboard.setData(ClipboardData(text: '${s.title}\n\n${s.body}'));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Sección copiada'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bg = colors.bg;
    final cardBg = colors.card;
    final textColor = colors.text;
    final subColor = colors.subtext;
    final borderColor = colors.border;
    final visible = _visibleIndices;
    final readMinutes = (_wordCount / 200).ceil().clamp(1, 999);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        toolbarHeight: 64,
        titleTextStyle: TextStyle(
          color: colors.text,
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.4,
        ),
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          color: colors.primary,
          onPressed: () => Navigator.pop(context),
        ),
        title: _searchOpen
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: textColor, fontSize: 15),
                cursorColor: colors.primary,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Buscar en el documento…',
                  hintStyle: TextStyle(color: subColor, fontSize: 15),
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : Text(
                widget.title,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w800),
              ),
        centerTitle: !_searchOpen,
        actions: [
          IconButton(
            tooltip: _searchOpen ? 'Cerrar búsqueda' : 'Buscar',
            icon: Icon(_searchOpen ? Icons.close_rounded : Icons.search_rounded),
            color: colors.primary,
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) {
                _searchController.clear();
                _query = '';
              }
            }),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            icon: Icon(Icons.unfold_more_rounded, color: colors.primary),
            color: colors.cardElevated,
            onSelected: (v) => v == 'expand' ? _expandAll() : _collapseAll(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'expand', child: Text('Expandir todo', style: TextStyle(color: textColor))),
              PopupMenuItem(value: 'collapse', child: Text('Contraer todo', style: TextStyle(color: textColor))),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(widget.icon, color: colors.primary, size: 32),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.title,
                          style: TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w900, color: textColor),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Última actualización: septiembre 2026',
                                style: TextStyle(color: subColor, fontSize: 13)),
                            Text('  ·  ', style: TextStyle(color: subColor, fontSize: 13)),
                            Text('≈ $readMinutes min de lectura',
                                style: TextStyle(color: subColor, fontSize: 13)),
                          ],
                        ),
                        if (_query.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            visible.isEmpty
                                ? 'Sin resultados para "${_query.trim()}"'
                                : '${visible.length} de ${widget.sections.length} secciones coinciden',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Column(
                        children: [
                          Icon(Icons.search_off_rounded, color: subColor, size: 40),
                          const SizedBox(height: 12),
                          Text('No se encontraron coincidencias',
                              style: TextStyle(color: subColor, fontSize: 14)),
                        ],
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, position) {
                        if (position == visible.length) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Kirux © 2026 — Todos los derechos reservados',
                                style: TextStyle(fontSize: 12, color: colors.subtext),
                              ),
                            ),
                          );
                        }
                        final index = visible[position];
                        final s = widget.sections[index];
                        final isExpanded = _expanded.contains(index);
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                              boxShadow: colors.cardShadow,
                            ),
                            child: ExpansionTile(
                              controller: _controllers[index],
                              initiallyExpanded: isExpanded,
                              onExpansionChanged: (v) => setState(() {
                                if (v) {
                                  _expanded.add(index);
                                } else {
                                  _expanded.remove(index);
                                }
                              }),
                              tilePadding:
                                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              childrenPadding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: s.color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(s.icon, color: s.color, size: 18),
                              ),
                              title: Text(
                                s.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: textColor,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Copiar sección',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.copy_rounded, size: 16, color: subColor),
                                    onPressed: () => _copySection(s),
                                  ),
                                  AnimatedRotation(
                                    turns: isExpanded ? 0.5 : 0,
                                    duration: const Duration(milliseconds: 200),
                                    child: Icon(Icons.expand_more_rounded, color: subColor),
                                  ),
                                ],
                              ),
                              children: [
                                _SectionBody(
                                  body: s.body,
                                  style: TextStyle(fontSize: 14, height: 1.75, color: subColor),
                                  linkColor: colors.primary,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: visible.length + 1,
                    ),
                  ),
              ],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 250),
                offset: _showScrollTop ? Offset.zero : const Offset(0, 2),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: _showScrollTop ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !_showScrollTop,
                    child: FloatingActionButton.small(
                      heroTag: 'scrollTop_${widget.title}',
                      backgroundColor: AppTheme.primaryColor,
                      onPressed: _scrollToTop,
                      child: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
                    ),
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

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static final _sections = [
    const LegalSection('1. Aceptación de los términos',
      'Al acceder, registrarte o utilizar Kirux en cualquiera de sus plataformas (móvil, escritorio o web), aceptas quedar plenamente vinculado por estos Términos y Condiciones y por nuestras Normas de la Comunidad.\n\nEstos términos se aplican a todos los visitantes, usuarios registrados y demás personas que interactúen con el servicio.\n\nKirux se reserva el derecho de actualizar estos términos para reflejar novedades legales o funcionales. Las modificaciones sustanciales se notificarán con antelación en la aplicación. El uso continuado del servicio tras dicha notificación constituye la aceptación de los nuevos términos.',
      Icons.handshake_rounded, Color(0xFF00C853)),

    const LegalSection('2. Elegibilidad, registro y seguridad',
      'Debes tener al menos 13 años para utilizar Kirux, o la edad mínima legal exigida en tu país de residencia para consentir el tratamiento de datos digitales (por ejemplo, 14 años en España conforme a la LOPDGDD, o 16 años en aquellos países de la Unión Europea que así lo dispongan). Los menores que no alcancen dicha edad deben contar con la debida autorización de sus progenitores o tutores legales.\n\nAl registrarte, garantizas que los datos facilitados son veraces. Eres el único responsable de:\n\n• Mantener la confidencialidad de tu contraseña y credenciales\n• Toda actividad realizada bajo tu cuenta de usuario\n• Notificar inmediatamente cualquier acceso no autorizado o incidente de seguridad a través de nuestro servidor oficial de Discord o escribiendo a: kiruxsocial@gmail.com\n\nQueda prohibido el registro de cuentas automatizadas (bots no autorizados) o la creación de múltiples perfiles con propósitos de acoso, spam o evasión de sanciones.',
      Icons.verified_user_rounded, Color(0xFF007AFF)),

    const LegalSection('3. Contenido y licencia del usuario',
      'Conservas en todo momento la titularidad y los derechos de autor sobre el contenido que creas y compartes en Kirux. Al publicar en la plataforma, otorgas a Kirux una licencia mundial, no exclusiva, gratuita y limitada técnicamente para alojar, transmitir, mostrar, adaptar (miniaturas, compresión multimedia) y distribuir dicho contenido únicamente para el funcionamiento operativo del servicio.\n\nCondiciones de la licencia:\n• Finaliza cuando eliminas tu contenido o tu cuenta de usuario\n• No implica cesión de derechos morales ni venta a terceros\n• Permite mostrar tus publicaciones en feeds, perfiles y herramientas de búsqueda de la plataforma\n\nEres el único responsable legal del contenido que decidas publicar en la comunidad.',
      Icons.article_rounded, Color(0xFFA855F7)),

    const LegalSection('4. Inteligencia Artificial y contenidos asistidos',
      'Kirux puede integrar herramientas y modelos de inteligencia artificial para asistencia de redacción, síntesis, traducción y moderación preventiva:\n\n• El usuario es el responsable final exclusivo del contenido generado o modificado con apoyo de IA que decida compartir públicamente\n• Queda terminantemente prohibido utilizar herramientas de IA dentro de Kirux para crear deepfakes difamatorios, imágenes de carácter íntimo sin consentimiento (NCII), suplantación de identidad o campañas de desinformación masiva\n• La IA puede generar incorrecciones o inexactitudes técnicas; recomendamos revisar y verificar siempre el texto antes de publicarlo\n• Kirux no asume responsabilidad por daños derivados del uso indebido de funciones asistidas por IA',
      Icons.smart_toy_rounded, Color(0xFF0EA5E9)),

    const LegalSection('5. Conducta prohibida y uso indebido',
      'Está estrictamente prohibido realizar cualquiera de las siguientes conductas:\n\n• Hostigar, intimidar, amenazar, difamar o acosar a otros usuarios tanto en espacios públicos como en mensajes directos (DMs)\n• Revelar datos privados o íntimos de terceros sin su consentimiento explícito (doxxing)\n• Difundir discursos de odio, racismo, violencia, discriminación o apología de delitos graves\n• Suplantar la identidad de personas, entidades u operadores oficiales de Kirux\n• Distribuir malware, enlaces maliciosos, esquemas de phishing o spam invasivo\n• Realizar ataques de denegación de servicio (DDoS), escaneos de puertos o intentos de vulneración a los servidores de Kirux\n• Explotar, compartir o promover cualquier material de abuso sexual infantil (tolerancia cero absoluta)',
      Icons.block_rounded, Color(0xFFEF4444)),

    const LegalSection('6. Publicaciones, anonimato y límites legales',
      'Kirux puede poner a disposición funciones de publicación anónima o confesiones comunitarias:\n\n• Alcance del anonimato: El anonimato se garantiza respecto a la visibilidad frente al resto de usuarios de la comunidad para fomentar la libre expresión honesta\n• Límite legal: El anonimato NO constituye un escudo de impunidad ante la comisión de delitos graves (amenazas de muerte, extorsión, delitos de odio o distribución de material ilícito) ni ante requerimientos debidamente justificados de autoridades judiciales competentes\n• El uso malicioso del modo anónimo para acosar o difamar conllevará la revocación inmediata de la función y la suspensión permanente de la cuenta',
      Icons.visibility_off_rounded, Color(0xFF6B7280)),

    const LegalSection('7. Propiedad intelectual de Kirux',
      'Todo el software, código fuente, interfaz gráfica, diseño de interacción, logotipos, elementos visuales, bases de datos y signos distintivos de Kirux son propiedad exclusiva de sus desarrolladores y creadores, encontrándose protegidos por las leyes de propiedad intelectual y competencia desleal.\n\nNo está permitido:\n• Copiar, descompilar, reproducir, sublicenciar o comercializar la plataforma o su código sin autorización previa y por escrito\n• Utilizar la identidad gráfica, marca o nombre de Kirux para confundir o desviar a los usuarios hacia servicios no oficiales',
      Icons.copyright_rounded, Color(0xFF059669)),

    const LegalSection('8. Moneda virtual, compras y suscripciones',
      'Kirux puede ofrecer bienes cosméticos, suscripciones de apoyo y moneda virtual comunitaria (Kirux Coins):\n\n• Todas las compras y aportaciones voluntarias tienen carácter definitivo y se destinan al sostenimiento operativo de los servidores del proyecto\n• Las Kirux Coins carecen de valor monetario fiduciario real y no son canjeables, reembolsables ni transferibles por dinero de curso legal\n• En caso de suspensión o cierre justificado de una cuenta por infracción grave de los términos o normas comunitarias, no procederá reembolso ni compensación por saldos o ventajas virtuales no consumidas',
      Icons.monetization_on_rounded, Color(0xFFFFB300)),

    const LegalSection('9. Retirada de contenido y propiedad ajena (Notice & Takedown)',
      'Si consideras que algún contenido publicado en Kirux infringe tus derechos de autor, tu intimidad personal o tu propia imagen, puedes solicitar su retirada inmediata:\n\n• Envía una notificación a kiruxsocial@gmail.com o abre un ticket de atención prioritaria en nuestro servidor de Discord\n• Indica la publicación o enlace infractor, la justificación de la titularidad o afección y una descripción del reclamo\n• El equipo de administración revisará y procederá a la retirada cautelar o definitiva conforme a las buenas prácticas de celeridad',
      Icons.report_problem_rounded, Color(0xFFEA580C)),

    const LegalSection('10. Moderación, suspensiones y derecho de apelación',
      'El equipo de administración se reserva la facultad de moderar, ocultar o eliminar contenido, así como suspender o dar de baja cuentas que vulneren los términos o atenten contra la seguridad de la comunidad.\n\nCuentas con derecho a apelar: Si estimas que una sanción ha sido impuesta por error, puedes solicitar una revisión fundamentada contactando a soporte a través de Discord o por correo electrónico en kiruxsocial@gmail.com.',
      Icons.shield_rounded, Color(0xFFDC2626)),

    const LegalSection('11. Actualizaciones continuas del software',
      'Kirux implementa mejoras continuas en sus clientes móvil y de escritorio:\n\n• La aplicación puede comprobar y descargar actualizaciones periódicas para garantizar la seguridad, corregir incidencias e introducir nuevas funcionalidades\n• Puedes verificar en cualquier momento el estado de la versión en Ajustes → Comprobar actualizaciones',
      Icons.system_update_rounded, Color(0xFF8B5CF6)),

    const LegalSection('12. Limitación de responsabilidad',
      'Kirux se ofrece "tal cual" y "según disponibilidad", como plataforma independiente en constante evolución técnica. Aunque adoptamos las medidas necesarias para garantizar la estabilidad y confidencialidad, no se garantiza la ausencia absoluta de interrupciones o fallos técnicos imprevistos derivados de proveedores de red o fuerza mayor.\n\nKirux no será responsable por daños indirectos o pérdidas consecuenciales derivadas del uso o imposibilidad de uso del servicio.',
      Icons.gavel_rounded, Color(0xFF6366F1)),

    const LegalSection('13. Ley aplicable y resolución pacífica',
      'Kirux es una iniciativa de desarrollo social gestionada por su equipo fundador entre Costa Rica y España. Cualquier discrepancia, duda o reclamación se abordará con carácter prioritario mediante el diálogo de buena fe, la negociación directa y la colaboración amistosa a través de nuestros canales de soporte.',
      Icons.balance_rounded, Color(0xFF374151)),

    const LegalSection('14. Canales oficiales de soporte y contacto',
      'Para consultas legales, técnicas o asistencia a la comunidad, nuestros canales oficiales centralizados son:\n\n• Servidor oficial de Discord (Atención directa y tickets): https://discord.gg/K8FQrFj7mK\n• Correo oficial de contacto y soporte: kiruxsocial@gmail.com\n\nRecomendamos Discord para una atención más ágil por parte del equipo de administración.',
      Icons.contact_support_rounded, Color(0xFF00C853)),
  ];

  @override
  Widget build(BuildContext context) => LegalScreen(
    title: 'Términos y Condiciones',
    icon: Icons.gavel_rounded,
    sections: _sections,
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static final _sections = [
    const LegalSection('1. Responsable del tratamiento de datos',
      'Kirux es una plataforma social independiente operada de forma coordinada por su equipo de desarrollo y administración en Costa Rica y España.\n\nAplicamos estándares de confidencialidad y minimización de datos en beneficio de la comunidad. Para ejercer tus derechos de privacidad o realizar consultas sobre tus datos personales, puedes comunicarte a través de:\n\n• Correo oficial de privacidad y soporte: kiruxsocial@gmail.com\n• Servidor oficial de Discord: https://discord.gg/K8FQrFj7mK',
      Icons.person_rounded, Color(0xFF00C853)),

    const LegalSection('2. Datos que recopilamos',
      'Recopilamos únicamente los datos necesarios para proveer una experiencia social segura y personalizada:\n\n• Datos de registro: nombre de usuario, dirección de correo electrónico, contraseña protegida mediante hash irreversible y fecha de nacimiento\n• Datos del perfil: fotografía de perfil (avatar), biografía, banner e insignias comunitarias\n• Contenido generado: publicaciones, comentarios, reacciones e interacciones públicas\n• Mensajería directa (DMs): mensajes intercambiados en chats privados entre usuarios\n• Datos técnicos y de seguridad: dirección IP, modelo de dispositivo, versión del sistema operativo y de la app para diagnóstico técnico, prevención de spam y seguridad de la infraestructura',
      Icons.storage_rounded, Color(0xFF007AFF)),

    const LegalSection('3. Finalidad del tratamiento',
      'Tus datos personales se tratan con los siguientes propósitos exclusivos:\n\n• Gestionar la creación, autenticación y mantenimiento de tu cuenta\n• Renderizar el feed social, perfiles, conexiones y notificaciones de interacción\n• Permitir la comunicación mediante mensajes privados entre miembros\n• Preservar la seguridad de la red social, mitigando ataques de fuerza bruta o suplantaciones\n• Proporcionarte soporte técnico y resolver reclamaciones de moderación',
      Icons.track_changes_rounded, Color(0xFFA855F7)),

    const LegalSection('4. Base legal del tratamiento',
      'El tratamiento de tus datos personales se fundamenta en:\n\n• Ejecución de la relación de servicio: necesaria para facilitarte acceso a las funciones solicitadas al registrarte en Kirux\n• Interés legítimo: para mantener la seguridad técnica de los servidores, prevenir abusos y depurar incidencias del software\n• Cumplimiento legal: en supuestos de requerimiento debidamente justificado por autoridades judiciales competentes\n• Consentimiento expreso: en funciones opcionales que actives en tu cuenta',
      Icons.verified_rounded, Color(0xFF059669)),

    const LegalSection('5. Privacidad en Mensajería Directa (DMs)',
      'Tus conversaciones privadas son confidenciales entre los participantes de la conversación:\n\n• Kirux no monitoriza activamente ni analiza tus mensajes privados con propósitos publicitarios o comerciales\n• Protocolo de reporte por abuso: En el caso de que un participante denuncie un mensaje privado por acoso, chantaje, extorsión o amenazas graves, el mensaje reportado podrá ser inspeccionado de manera puntual por el equipo de moderación con el único objeto de procesar la denuncia y aplicar la sanción correspondiente',
      Icons.lock_rounded, Color(0xFF0EA5E9)),

    const LegalSection('6. No comercialización y proveedores de infraestructura',
      'No vendemos, alquilamos ni comercializamos tus datos personales con terceros bajo ninguna circunstancia.\n\nÚnicamente se transmiten datos a proveedores técnicos estrictamente indispensables para la infraestructura del servicio:\n\n• Servidores privados virtuales (VPS) con cortafuegos y cifrado TLS\n• Servicios de entrega de notificaciones en tiempo real (Firebase Cloud Messaging)\n• Servicios transaccionales de correo electrónico para seguridad y autenticación',
      Icons.share_rounded, Color(0xFFF59E0B)),

    const LegalSection('7. Medidas de seguridad y cifrado',
      'Implementamos prácticas de seguridad acordes al estado de la técnica:\n\n• Contraseñas protegidas mediante algoritmos de derivación irreversibles de alta seguridad (bcrypt)\n• Todo el tráfico entre tu cliente y el servidor se transmite cifrado mediante protocolos HTTPS, TLS y WebSockets seguros (WSS)\n• Autenticación mediante tokens JWT firmados criptográficamente',
      Icons.security_rounded, Color(0xFFDC2626)),

    const LegalSection('8. Retención y eliminación de datos (Derecho al olvido)',
      'Conservamos tus datos mientras mantengas tu cuenta activa. Puedes solicitar la supresión completa de tu cuenta y contenido asociado en cualquier momento:\n\n• Directamente desde los Ajustes de la aplicación\n• Solicitándolo a nuestro correo oficial: kiruxsocial@gmail.com o vía Discord\n\nUna vez solicitada, la información identificativa se purga o anonimiza irreversiblemente de las bases de datos de producción en un plazo no superior a 30 días, salvo datos de registro técnico legalmente requeridos.',
      Icons.schedule_rounded, Color(0xFF6366F1)),

    const LegalSection('9. Derechos del usuario (RGPD / Normativa de privacidad)',
      'De conformidad con la normativa de protección de datos aplicable (incluyendo el RGPD europeo y normativas de privacidad de América Latina), puedes ejercer los siguientes derechos:\n\n• Acceso: solicitar conocer qué datos personales tuyos tratamos\n• Rectificación: solicitar la corrección de datos inexactos o incompletos\n• Supresión: solicitar la eliminación de tu cuenta y datos asociados\n• Limitación y oposición: oponerte al tratamiento o solicitar limitaciones en supuestos legalmente previstos\n• Portabilidad: obtener una copia de tus publicaciones en formato digital\n\nPuedes ejercer estos derechos escribiéndonos a: kiruxsocial@gmail.com',
      Icons.admin_panel_settings_rounded, Color(0xFF8B5CF6)),

    const LegalSection('10. Protección de menores',
      'Kirux no está orientado a menores de 13 años (o la edad mínima de consentimiento digital en tu país, como 14 años en España). Si tienes sospecha fundada de que un menor por debajo del límite legal ha creado una cuenta sin autorización parental, avísanos de inmediato a kiruxsocial@gmail.com para proceder a su eliminación prioritaria.',
      Icons.child_care_rounded, Color(0xFFEC4899)),

    const LegalSection('11. Modificaciones de esta política',
      'Podemos actualizar esta política para incorporar mejoras o adecuaciones funcionales. Cualquier modificación relevante se comunicará dentro de la aplicación para que puedas revisarla oportunamente.',
      Icons.update_rounded, Color(0xFF374151)),

    const LegalSection('12. Contacto y autoridades de control',
      'Para cualquier inquietud sobre el tratamiento de tus datos personales, puedes contactar prioritariamente con nuestro equipo en:\n\n• Servidor oficial de Discord: https://discord.gg/K8FQrFj7mK\n• Correo oficial: kiruxsocial@gmail.com\n\nEntidades de referencia en materia de protección de datos:\n• España: Agencia Española de Protección de Datos (AEPD) — www.aepd.es\n• Costa Rica: Agencia de Protección de Datos de los Habitantes (PRODHAB) — www.prodhab.go.cr',
      Icons.contact_support_rounded, Color(0xFF00C853)),
  ];

  @override
  Widget build(BuildContext context) => LegalScreen(
    title: 'Política de Privacidad',
    icon: Icons.privacy_tip_rounded,
    sections: _sections,
  );
}

class CommunityGuidelinesScreen extends StatelessWidget {
  const CommunityGuidelinesScreen({super.key});

  static final _sections = [
    const LegalSection('1. Respeto mutuo y convivencia positiva',
      'Kirux es una comunidad para conectar, compartir y debatir libremente, pero siempre desde el respeto:\n\n• Trata a los demás miembros como te gustaría ser tratado\n• No se toleran descalificaciones personales, burlas degradantes, humillaciones ni campañas organizadas de hostigamiento contra ningún usuario\n• Las discrepancias de opinión son bienvenidas; los ataques personales no lo son',
      Icons.favorite_rounded, Color(0xFFEC4899)),

    const LegalSection('2. Tolerancia cero al odio y a la violencia',
      'Queda terminantemente prohibido:\n\n• Cualquier manifestación de odio, discriminación o degradación por motivos de raza, nacionalidad, etnia, religión, género, identidad de género, orientación sexual, edad o discapacidad\n• Amenazas directas o indirectas de violencia física hacia otras personas\n• Apología o incitación al suicidio, a las autolesiones o a actos terroristas',
      Icons.gavel_rounded, Color(0xFFDC2626)),

    const LegalSection('3. Publicaciones anónimas responsables',
      'El modo anónimo y de confesiones existe para expresarte con franqueza sin revelar tu perfil público:\n\n• Está prohibido usar el anonimato como escudo para lanzar ataques cobardes, difamaciones o bulos sobre terceros\n• El mal uso del anonimato implicará la revocación inmediata de la función para tu usuario y la aplicación de sanciones sobre tu cuenta principal',
      Icons.visibility_off_rounded, Color(0xFF6B7280)),

    const LegalSection('4. Privacidad ajena y prohibición absoluta de doxxing',
      'Respeta la intimidad de los demás:\n\n• Está terminantemente prohibido publicar datos privados de terceros sin su consentimiento explícito: números de teléfono, direcciones físicas, documentos de identidad, lugares de trabajo, contraseñas o chats privados\n• La difusión de imágenes privadas no consentidas provocará la expulsión fulminante de la plataforma',
      Icons.lock_rounded, Color(0xFF0284C7)),

    const LegalSection('5. Contenido explícito y protección integral a menores',
      'Para preservar un entorno seguro para todos:\n\n• No se permite la publicación de contenido pornográfico explícito ni material extremadamente violento (gore) en los espacios públicos del feed\n• Tolerancia cero absoluta ante cualquier contenido de abuso, explotación o sexualización de menores: se sancionará con baneo de por vida y denuncia inmediata ante las fuerzas y cuerpos de seguridad',
      Icons.child_care_rounded, Color(0xFFE11D48)),

    const LegalSection('6. Spam, fraudes y suplantación de identidad',
      'Mantengamos los espacios libres de engaños:\n\n• Prohibido el envío masivo de publicidad no deseada, enlaces de afiliados engañosos, esquemas piramidales o software malicioso\n• No suplantes a otros miembros, creadores ni te hagas pasar por miembros del equipo de administración de Kirux',
      Icons.block_rounded, Color(0xFFF59E0B)),

    const LegalSection('7. Sistema de reportes y sanciones progresivas',
      'La comunidad la construimos entre todos:\n\n• Si detectas un contenido o usuario infractor, utiliza el botón "Reportar" disponible en cada publicación, comentario o mensaje\n• Las sanciones aplicables comprenden: retirada de publicaciones, avisos formales, silenciamiento temporal, bloqueo de funciones (anónimo o DMs) y suspensión permanente de la cuenta',
      Icons.shield_rounded, Color(0xFF10B981)),
  ];

  @override
  Widget build(BuildContext context) => LegalScreen(
    title: 'Normas de la Comunidad',
    icon: Icons.people_rounded,
    sections: _sections,
  );
}

class CookiesScreen extends StatelessWidget {
  const CookiesScreen({super.key});

  static final _sections = [
    const LegalSection('1. ¿Qué tecnologías de almacenamiento utilizamos?',
      'En aplicaciones móviles como Kirux (Android e iOS), no empleamos cookies tradicionales de navegador web con fines publicitarios. En su lugar, utilizamos mecanismos de almacenamiento local seguro del sistema (SharedPreferences y FlutterSecureStorage) para garantizar una experiencia de usuario rápida, fluida y persistente.',
      Icons.info_rounded, Color(0xFF00C853)),

    const LegalSection('2. Elementos que se guardan localmente en tu dispositivo',
      'Kirux guarda en tu dispositivo exclusivamente los datos técnicos necesarios para el correcto funcionamiento de tu sesión:\n\n• Token de autenticación seguro (JWT): para que no tengas que ingresar tus credenciales cada vez que abres la aplicación\n• Preferencia de apariencia: si has configurado modo oscuro, modo claro o ajuste del sistema\n• Caché multimedia temporal: avatares e imágenes visualizadas para acelerar la carga y minimizar el consumo de datos de red móvil\n• Parámetros de notificaciones: configuración de alertas y avisos que decides recibir',
      Icons.storage_rounded, Color(0xFF007AFF)),

    const LegalSection('3. Almacenamiento estrictamente técnico y esencial',
      'La totalidad de los datos locales almacenados tienen naturaleza puramente técnica y funcional. Sin ellos, la aplicación no podría recordar tu identidad ni mantener tus preferencias personalizadas de uso.',
      Icons.lock_rounded, Color(0xFFDC2626)),

    const LegalSection('4. Control, borrado y gestión por el usuario',
      'Tienes el control absoluto sobre los datos locales de tu dispositivo en todo momento:\n\n• Al pulsar "Cerrar sesión" en los Ajustes, se eliminan inmediatamente tus tokens de autenticación del almacenamiento local\n• Puedes vaciar la memoria caché o borrar los datos completos de la app desde los Ajustes de Aplicaciones de tu teléfono Android o iOS\n• Al desinstalar Kirux de tu dispositivo, se suprimen todos los datos almacenados localmente de forma automática',
      Icons.settings_rounded, Color(0xFF6366F1)),

    const LegalSection('5. Servicios complementarios de infraestructura',
      'Para la recepción de avisos y notificaciones en tiempo real, se emplea el servicio seguro de Firebase Cloud Messaging (FCM), sin instalación de rastreadores publicitarios externos ni venta de perfiles de navegación a redes comerciales.',
      Icons.extension_rounded, Color(0xFF0EA5E9)),

    const LegalSection('6. Contacto y consultas técnicas',
      'Kirux es una plataforma social independiente desarrollada y gestionada entre Costa Rica y España.\n\nPara cualquier duda técnica o aclaración sobre cómo se almacena tu información:\n\n• Servidor oficial de Discord: https://discord.gg/K8FQrFj7mK\n• Correo oficial: kiruxsocial@gmail.com',
      Icons.contact_support_rounded, Color(0xFF00C853)),
  ];

  @override
  Widget build(BuildContext context) => LegalScreen(
    title: 'Almacenamiento y Cookies',
    icon: Icons.cookie_rounded,
    sections: _sections,
  );
}
