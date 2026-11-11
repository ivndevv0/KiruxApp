import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class HelpFaqItem {
  final String id;
  final String category;
  final String question;
  final String answer;
  final IconData icon;

  const HelpFaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
    required this.icon,
  });
}

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'Todas';
  final Set<String> _expandedIds = {'dms-reply', 'feed-filters'};

  static const List<String> _categories = [
    'Todas',
    'Comunidades y Espacios',
    'Rachas y Actividad',
    'Insignias y Perfil',
    'Mensajes y DMs',
    'Feed y Filtros',
    'Cuenta y Seguridad',
    'Betatesters y Roles',
    'Rendimiento y Caché',
    'Normas y Moderación',
  ];

  static const List<HelpFaqItem> _faqs = [
    // --- COMUNIDADES Y ESPACIOS ---
    HelpFaqItem(
      id: 'comm-what-is',
      category: 'Comunidades y Espacios',
      question: '¿Qué son las Comunidades de Kirux y cómo funcionan?',
      answer:
          'Las Comunidades son espacios temáticos dedicados donde los usuarios pueden compartir publicaciones, debatir e interactuar en torno a intereses concretos (gaming, tecnología, arte, música, memes, etc.). Cada comunidad cuenta con su propio muro de publicaciones, miembros y normas específicas.',
      icon: Icons.groups_rounded,
    ),
    HelpFaqItem(
      id: 'comm-create-cat',
      category: 'Comunidades y Espacios',
      question: '¿Cómo creo una comunidad y por qué es obligatoria la categoría?',
      answer:
          'Para crear una comunidad, pulsa el botón flotante "Crear" dentro de la sección Comunidades. Deberás ingresar un nombre identificativo, una descripción y seleccionar obligatoriamente una categoría temática. La categoría es obligatoria para garantizar que otros usuarios puedan descubrir tu espacio mediante los filtros temáticos de exploración.',
      icon: Icons.add_circle_outline_rounded,
    ),
    HelpFaqItem(
      id: 'comm-join-leave',
      category: 'Comunidades y Espacios',
      question: '¿Cómo unirme o salir de una comunidad?',
      answer:
          'En el listado de comunidades o dentro del perfil de cualquier comunidad, presiona el botón "Unirme". A partir de ese momento, verás la comunidad en tu pestaña "Mis Comunidades" y podrás publicar libremente. Para abandonarla, pulsa el botón "Siguiendo" y confirma tu salida.',
      icon: Icons.group_add_rounded,
    ),
    HelpFaqItem(
      id: 'comm-publish',
      category: 'Comunidades y Espacios',
      question: '¿Cómo publicar dentro de una comunidad?',
      answer:
          'Entra en la comunidad donde seas miembro y utiliza la barra de creación de publicaciones situada en la parte superior. Las publicaciones quedarán archivadas en el muro de esa comunidad y serán visibles para todos sus miembros.',
      icon: Icons.post_add_rounded,
    ),

    // --- RACHAS Y ACTIVIDAD ---
    HelpFaqItem(
      id: 'streak-activity-daily',
      category: 'Rachas y Actividad',
      question: '¿Cómo funciona la Racha Diaria de Actividad (🔥)?',
      answer:
          'La Racha Diaria de Actividad premia tu constancia en Kirux. Para mantenerla e incrementarla, simplemente debes navegar y usar la app al menos 10 minutos al día acumulados. El indicador de fuego 🔥 mostrará tu progreso en tiempo real. Cuentas con un margen flexible de hasta 42 horas antes de que la racha se reinicie por inactividad.',
      icon: Icons.local_fire_department_rounded,
    ),
    HelpFaqItem(
      id: 'streak-chat-dms',
      category: 'Rachas y Actividad',
      question: '¿Cómo funcionan las rachas de conversación en los Chats directos?',
      answer:
          'Al mantener una conversación activa con un amigo y enviarse mensajes mutuamente todos los días, aparecerá un icono de fuego con un contador numérico junto al nombre del chat. Si pasan más de 24 horas sin que ninguno de los dos envíe un mensaje, la racha de conversación caducará.',
      icon: Icons.whatshot_rounded,
    ),
    HelpFaqItem(
      id: 'streak-lost-prevent',
      category: 'Rachas y Actividad',
      question: '¿Qué ocurre si pierdo mi racha o cómo puedo evitarlo?',
      answer:
          'Si superas las 42 horas sin acumular tus 10 minutos de actividad en la app, la racha volverá automáticamente a 0. Puedes revisar el tiempo restante en cualquier momento tocando la píldora de racha en tu perfil o en la barra superior del inicio.',
      icon: Icons.timer_outlined,
    ),

    // --- INSIGNIAS Y PERFIL ---
    HelpFaqItem(
      id: 'badges-how-equip',
      category: 'Insignias y Perfil',
      question: '¿Cómo desbloqueo y equipo insignias (badges) en mi perfil?',
      answer:
          'Las insignias se obtienen al participar en eventos de la comunidad, aniversarios, donaciones, racha de actividad o al colaborar como betatester. Ve a tu Perfil > "Insignias" para ver tu vitrina personal y pulsa sobre cualquier insignia desbloqueada para equiparla junto a tu nombre.',
      icon: Icons.military_tech_rounded,
    ),
    HelpFaqItem(
      id: 'badges-where-shown',
      category: 'Insignias y Perfil',
      question: '¿Dónde se muestran mis insignias equipadas y roles?',
      answer:
          'Tu insignia principal equipada y tus iconos de rol (MOD, DEV, BETA, etc.) son visibles para toda la comunidad justo al lado de tu nombre en tu Perfil, en tus publicaciones en el feed, en tus comentarios y en la cabecera de tus chats privados.',
      icon: Icons.workspace_premium_rounded,
    ),
    HelpFaqItem(
      id: 'profile-customize',
      category: 'Insignias y Perfil',
      question: '¿Cómo personalizar mi foto de perfil, banner y biografía?',
      answer:
          'Desde tu Perfil, pulsa el botón "Editar Perfil" o el icono de cámara sobre tu avatar o banner. Podrás seleccionar cualquier imagen de tu galería, recortarla a tu gusto y redactar una biografía personalizada que describa tus aficiones o gustos.',
      icon: Icons.edit_note_rounded,
    ),

    // --- MENSAJES Y DMS ---
    HelpFaqItem(
      id: 'dms-reply',
      category: 'Mensajes y DMs',
      question: '¿Cómo respondo o cito un mensaje específico en DMs?',
      answer:
          'En cualquier conversación directa, desliza suavemente el mensaje hacia la derecha o manténlo pulsado y selecciona "Responder". Aparecerá una vista previa de cita sobre la barra de entrada y, al enviar, el mensaje quedará permanentemente enlazado con la autoría y texto original tanto en el móvil como en Windows.',
      icon: Icons.reply_rounded,
    ),
    HelpFaqItem(
      id: 'comments-reply',
      category: 'Mensajes y DMs',
      question: '¿Cómo responder a un comentario que ya era una respuesta?',
      answer:
          'Pulsa el botón "Responder" situado directamente debajo del comentario al que deseas contestar. Kirux registrará la referencia exacta y mostrará la indicación "↳ en respuesta a @usuario", manteniendo la coherencia de los hilos de conversación.',
      icon: Icons.forum_rounded,
    ),
    HelpFaqItem(
      id: 'dms-media-voice',
      category: 'Mensajes y DMs',
      question: '¿Puedo enviar imágenes, audios y archivos en los mensajes?',
      answer:
          'Sí. En la barra inferior del chat dispones del icono de galería para adjuntar imágenes y fotos, así como del botón de micrófono para grabar y enviar notas de voz de alta fidelidad al instante.',
      icon: Icons.mic_rounded,
    ),

    // --- FEED Y FILTROS ---
    HelpFaqItem(
      id: 'feed-filters',
      category: 'Feed y Filtros',
      question: '¿Cómo funcionan los filtros del feed (Para Ti, Recientes, Siguiendo, etc.)?',
      answer:
          'Puedes alternar entre filtros desde la barra superior de píldoras o el menú de filtro:\n• Para Ti: algoritmo de relevancia y frescura.\n• Siguiendo: publicaciones exclusivas de cuentas que sigues.\n• Recientes: orden cronológico descendente en tiempo real.\n• Populares: publicaciones con más me gustas y comentarios.\n• Multimedia: solo publicaciones con fotos o vídeos.\n• Encuestas: publicaciones que contienen votaciones activas.',
      icon: Icons.filter_alt_rounded,
    ),
    HelpFaqItem(
      id: 'anonymous-mode',
      category: 'Feed y Filtros',
      question: '¿Qué es el modo Anónimo y cómo protege mi privacidad?',
      answer:
          'Al seleccionar la pestaña "Anónimos 🎭" en el inicio, tu identidad queda completamente desvinculada del contenido: tu avatar, nombre y perfil no son visibles ni almacenados públicamente en la publicación. Es ideal para desahogos, preguntas personales y confesiones.',
      icon: Icons.masks_rounded,
    ),
    HelpFaqItem(
      id: 'polls-voting',
      category: 'Feed y Filtros',
      question: '¿Cómo crear encuestas interactivas en mis posts?',
      answer:
          'Al pulsar el botón para redactar un nuevo post, toca el icono de encuesta (gráfico de barras) e introduce entre 2 y 4 opciones. Cualquier usuario podrá votar una sola vez y las estadísticas de voto se actualizarán de forma dinámica.',
      icon: Icons.poll_rounded,
    ),

    // --- CUENTA Y SEGURIDAD ---
    HelpFaqItem(
      id: 'account-security',
      category: 'Cuenta y Seguridad',
      question: '¿Cómo protejo mi cuenta y qué hago si pierdo mi acceso?',
      answer:
          'Es fundamental registrar un correo electrónico real en tu perfil para recibir notificaciones de seguridad y códigos de recuperación. Si olvidas tu contraseña, puedes solicitar el restablecimiento mediante código PIN desde la pantalla de inicio de sesión.',
      icon: Icons.shield_rounded,
    ),
    HelpFaqItem(
      id: 'account-private',
      category: 'Cuenta y Seguridad',
      question: '¿Cómo activar la cuenta privada?',
      answer:
          'Desde Ajustes > Privacidad y Seguridad > "Cuenta Privada", activa el interruptor. Cuando tu cuenta es privada, solo los usuarios a los que apruebes como seguidores podrán ver tus publicaciones, multimedia y lista de seguidos.',
      icon: Icons.lock_outline_rounded,
    ),
    HelpFaqItem(
      id: 'account-sessions',
      category: 'Cuenta y Seguridad',
      question: '¿Cómo ver y cerrar sesiones abiertas en otros dispositivos?',
      answer:
          'En Ajustes > Seguridad > "Dispositivos conectados", puedes revisar la lista de teléfonos y ordenadores donde tu sesión está activa con su fecha de último acceso. Pulsa "Cerrar sesión en todos los demás dispositivos" para revocar el acceso remotamente.',
      icon: Icons.devices_rounded,
    ),

    // --- BETATESTERS Y ROLES ---
    HelpFaqItem(
      id: 'betatester-role',
      category: 'Betatesters y Roles',
      question: '¿Qué es el rol Betatester y cómo puedo conseguir la insignia 🧪?',
      answer:
          'Los Betatesters son usuarios de la comunidad que prueban compilaciones preliminares antes de su lanzamiento global, sugieren mejoras y reportan errores. Si eres activo en nuestro servidor oficial de Discord y ayudas a verificar novedades, el equipo de administración te otorgará el rol y la insignia 🧪 en tu perfil, posts y chats.',
      icon: Icons.science_rounded,
    ),
    HelpFaqItem(
      id: 'beta-updates-channel',
      category: 'Betatesters y Roles',
      question: '¿Cómo recibo las actualizaciones preliminares beta?',
      answer:
          'Si tu cuenta posee el rol de Betatester, recibirás avisos de actualización prioritarios a través de nuestro canal beta exclusivo. Las actualizaciones beta se descargan de forma segura e incluyen las últimas novedades en desarrollo antes que nadie.',
      icon: Icons.system_update_rounded,
    ),

    // --- RENDIMIENTO Y CACHÉ ---
    HelpFaqItem(
      id: 'performance-cache',
      category: 'Rendimiento y Caché',
      question: '¿Por qué la app va lenta o ocupa espacio y cómo solucionarlo?',
      answer:
          'A medida que navegas y visualizas imágenes, la app conserva archivos temporales para ahorrar datos móviles. Puedes liberar memoria en cualquier momento yendo a:\nAjustes > Rendimiento y Almacenamiento > "Liberar espacio ahora".\nEsto vacía la caché de imágenes de disco y memoria sin cerrar tu sesión ni borrar tus publicaciones.',
      icon: Icons.cleaning_services_rounded,
    ),
    HelpFaqItem(
      id: 'themes-info',
      category: 'Rendimiento y Caché',
      question: '¿Qué temas visuales existen y consumen más batería o datos?',
      answer:
          'Kirux incluye 7 temas de ultra bajo consumo:\n• Claro: nítido, elegante y moderno.\n• Kirux Dark: modo oscuro clásico con acento esmeralda.\n• Medianoche OLED: noche cósmica profunda con azul estelar.\n• Cyberpunk Neón: negro asfalto con amarillo eléctrico y rosa neón.\n• Sunset Cálido: atardecer crepuscular con gradientes ámbar y frambuesa.\n• Aurora Boreal: resplandor ártico en verde teal y cian glaciar.\n• Nebula Cósmica: espacio profundo con violeta eléctrico y magenta.\nNingún tema consume datos adicionales (pesan menos de 15 KB de código nativo) y los temas oscuros ahorran batería en pantallas AMOLED.',
      icon: Icons.palette_rounded,
    ),

    // --- NORMAS Y MODERACIÓN ---
    HelpFaqItem(
      id: 'moderation-rules',
      category: 'Normas y Moderación',
      question: '¿Cómo reportar contenido inapropiado o bloquear a alguien?',
      answer:
          'En cualquier publicación o perfil, pulsa el menú de opciones (tres puntos) y elige "Denunciar publicación" o "Bloquear usuario". Un usuario bloqueado no podrá ver tu perfil ni enviarte mensajes. Los reportes son evaluados por moderadores de forma confidencial.',
      icon: Icons.gavel_rounded,
    ),
    HelpFaqItem(
      id: 'community-guidelines',
      category: 'Normas y Moderación',
      question: '¿Cuáles son las reglas básicas de convivencia en Kirux?',
      answer:
          'En Kirux promovemos el respeto mutuo, la libertad de expresión constructiva y un espacio libre de acoso, odio, spam o contenidos ilícitos. Las cuentas que infrinjan estas normas pueden ser silenciadas, suspendidas temporalmente o canceladas definitivamente.',
      icon: Icons.policy_rounded,
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<HelpFaqItem> get _filteredFaqs {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _faqs.where((faq) {
      final matchesCategory = _selectedCategory == 'Todas' || faq.category == _selectedCategory;
      if (!matchesCategory) return false;
      if (query.isEmpty) return true;
      return faq.question.toLowerCase().contains(query) ||
          faq.answer.toLowerCase().contains(query) ||
          faq.category.toLowerCase().contains(query);
    }).toList();
  }

  void _toggleExpanded(String id) {
    setState(() {
      if (_expandedIds.contains(id)) {
        _expandedIds.remove(id);
      } else {
        _expandedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = colors.isDark;
    final bg = colors.bg;
    final cardBg = colors.card;
    final textColor = colors.text;
    final subtextColor = colors.subtext;
    final borderColor = colors.border;
    final primary = colors.primary;

    final results = _filteredFaqs;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Centro de Ayuda'),
        backgroundColor: colors.surface,
        foregroundColor: textColor,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Discord Oficial',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () => UrlHelper.openUrl('https://discord.gg/K8FQrFj7mK'),
          ),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    primary.withValues(alpha: isDark ? 0.22 : 0.12),
                    colors.secondary.withValues(alpha: isDark ? 0.18 : 0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(alpha: 0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.help_outline_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿En qué podemos ayudarte?',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Preguntas frecuentes y respuestas rápidas para resolver tus dudas.',
                              style: TextStyle(fontSize: 12.5, color: subtextColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Buscar dudas, citas, filtros, temas, caché...',
                      hintStyle: TextStyle(color: subtextColor.withValues(alpha: 0.7), fontSize: 13.5),
                      prefixIcon: Icon(Icons.search_rounded, color: primary, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear_rounded, color: subtextColor, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: colors.inputBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: primary, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final cat = _categories[i];
                  final isSel = cat == _selectedCategory;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: isSel,
                    onSelected: (val) {
                      if (val) setState(() => _selectedCategory = cat);
                    },
                    selectedColor: primary,
                    backgroundColor: colors.chipBg,
                    labelStyle: TextStyle(
                      color: isSel ? (isDark ? Colors.black : Colors.white) : subtextColor,
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: isSel ? primary : borderColor),
                    ),
                    showCheckmark: false,
                  );
                },
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          if (results.isEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(32),
                alignment: Alignment.center,
                child: Column(
                  children: [
                    Icon(Icons.search_off_rounded, size: 52, color: subtextColor.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text(
                      'No se encontraron preguntas',
                      style: TextStyle(color: textColor, fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Prueba con otros términos de búsqueda o cambia la categoría.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: subtextColor, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final item = results[i];
                    final isExpanded = _expandedIds.contains(item.id);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isExpanded ? primary.withValues(alpha: 0.5) : borderColor,
                          width: isExpanded ? 1.5 : 1,
                        ),
                        boxShadow: isExpanded ? colors.cardShadow : null,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            key: ValueKey('faq-${item.id}'),
                            initiallyExpanded: isExpanded,
                            onExpansionChanged: (_) => _toggleExpanded(item.id),
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: (isExpanded ? primary : colors.chipBg).withValues(alpha: isExpanded ? 0.15 : 1.0),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                item.icon,
                                color: isExpanded ? primary : subtextColor,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              item.question,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: isExpanded ? FontWeight.w700 : FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                item.category,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: primary,
                                ),
                              ),
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: colors.inputBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor.withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  item.answer,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.55,
                                    color: textColor.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: primary,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    ),
                                    icon: const Icon(Icons.copy_rounded, size: 14),
                                    label: const Text('Copiar respuesta', style: TextStyle(fontSize: 12)),
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(text: '${item.question}\n\n${item.answer}'));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: const Text('Respuesta copiada al portapapeles'),
                                          behavior: SnackBarBehavior.floating,
                                          duration: const Duration(seconds: 2),
                                          backgroundColor: primary,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: results.length,
                ),
              ),
            ),

          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.headset_mic_rounded, color: primary, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '¿No encontraste lo que buscabas?',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Para evitar saturar el canal de tickets y correos, la mayor parte de incidencias comunes se resuelven en nuestra comunidad de Discord con guías comunitarias y el equipo de soporte.',
                    style: TextStyle(fontSize: 12.5, color: subtextColor, height: 1.45),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primary,
                        side: BorderSide(color: primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Unirse a la Comunidad en Discord', style: TextStyle(fontWeight: FontWeight.w700)),
                      onPressed: () => UrlHelper.openUrl('https://discord.gg/K8FQrFj7mK'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
