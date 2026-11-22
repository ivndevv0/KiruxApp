import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/community/community_model.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import 'community_visuals.dart';

/// Modal de publicación exclusivo para comunidades con diseño diferenciado,
/// selector de destino (solo comunidad vs comunidad + feed) y soporte multimedia.
class CommunityPostBottomSheet extends StatefulWidget {
  final CommunityModel community;
  final UserModel? currentUser;
  final VoidCallback? onPosted;

  const CommunityPostBottomSheet({
    super.key,
    required this.community,
    this.currentUser,
    this.onPosted,
  });

  @override
  State<CommunityPostBottomSheet> createState() =>
      _CommunityPostBottomSheetState();
}

class _CommunityPostBottomSheetState extends State<CommunityPostBottomSheet> {
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ImagePicker _picker = ImagePicker();

  bool _isPosting = false;
  bool _showInFeed =
      false; // Por defecto a la comunidad; usuario puede activar feed
  bool _isAnonymous = false;
  bool _isAnnouncement = false;
  bool _showRules = false;

  final List<XFile> _selectedImages = [];
  final List<Uint8List> _selectedImageBytes = [];
  XFile? _selectedVideo;

  // Encuesta opcional
  bool _hasPoll = false;
  final TextEditingController _pollQuestionCtrl = TextEditingController();
  final List<TextEditingController> _pollOptionCtrls = [
    TextEditingController(),
    TextEditingController(),
  ];

  @override
  void dispose() {
    _textCtrl.dispose();
    _focusNode.dispose();
    _pollQuestionCtrl.dispose();
    for (final c in _pollOptionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      if (_selectedVideo != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Quita el vídeo antes de añadir fotos.')),
        );
        return;
      }
      HapticFeedback.lightImpact();
      final images = await _picker.pickMultiImage(
        imageQuality: 82,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (!mounted) return;
      if (images.isNotEmpty) {
        final remaining = 4 - _selectedImages.length;
        if (remaining <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cada publicación admite hasta 4 imágenes.'),
            ),
          );
          return;
        }
        final toAdd = images.take(remaining).toList();
        final bytes =
            await Future.wait(toAdd.map((image) => image.readAsBytes()));
        if (!mounted) return;
        if (images.length > remaining) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Puedes añadir hasta 4 imágenes por publicación; se añadieron las disponibles.'),
            ),
          );
        }
        if (toAdd.isNotEmpty) {
          setState(() {
            _selectedImages.addAll(toAdd);
            _selectedImageBytes.addAll(bytes);
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudieron cargar las imágenes: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    if (_selectedImages.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Quita las fotos antes de añadir un vídeo.')),
      );
      return;
    }
    try {
      HapticFeedback.lightImpact();
      final video = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );
      if (video != null && mounted) setState(() => _selectedVideo = video);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo seleccionar el vídeo: $error')),
      );
    }
  }

  void _removeImage(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedImages.removeAt(index);
      _selectedImageBytes.removeAt(index);
    });
  }

  Future<void> _submitPost() async {
    if (_isPosting) return;
    final rawText = _textCtrl.text.trim();
    final pollOptions = _pollOptionCtrls
        .map((controller) => controller.text.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    final hasValidPoll = _hasPoll &&
        _pollQuestionCtrl.text.trim().isNotEmpty &&
        pollOptions.length >= 2;
    if (rawText.isEmpty &&
        _selectedImages.isEmpty &&
        _selectedVideo == null &&
        !hasValidPoll) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe algo o adjunta una imagen antes de publicar'),
          backgroundColor: Colors.orangeAccent,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isPosting = true);
    HapticFeedback.mediumImpact();

    try {
      List<String> uploadedUrls = [];
      if (_selectedImages.isNotEmpty) {
        uploadedUrls = [];
        for (var offset = 0; offset < _selectedImages.length; offset += 2) {
          final end = offset + 2 < _selectedImages.length
              ? offset + 2
              : _selectedImages.length;
          final results = await Future.wait(
            _selectedImages
                .sublist(offset, end)
                .map((image) => ApiService.uploadImage(
                      image,
                      throwOnError: true,
                    )),
          );
          if (results.any((url) => url == null || url.isEmpty)) {
            throw StateError("No se pudieron subir todas las imágenes.");
          }
          uploadedUrls.addAll(results.cast<String>());
        }
      }

      String? uploadedVideoUrl;
      if (_selectedVideo != null) {
        uploadedVideoUrl = await ApiService.uploadVideo(
          _selectedVideo!,
          throwOnError: true,
        );
        if (uploadedVideoUrl == null || uploadedVideoUrl.isEmpty) {
          throw StateError('No se pudo subir el vídeo.');
        }
      }

      String? pollQ;
      List<String>? pollOpts;
      if (hasValidPoll) {
        pollQ = _pollQuestionCtrl.text.trim();
        pollOpts = pollOptions;
      }

      await ApiService.createPost(
        content: rawText,
        isAnonymous: _isAnonymous,
        communityId: widget.community.id,
        showInFeed: _showInFeed,
        isAnnouncement: _isAnnouncement,
        imageUrls: uploadedUrls.isNotEmpty ? uploadedUrls : null,
        imageUrl: uploadedUrls.isNotEmpty ? uploadedUrls.first : null,
        videoUrl: uploadedVideoUrl,
        pollQuestion: pollQ,
        pollOptions: pollOpts,
      );

      if (mounted) {
        HapticFeedback.heavyImpact();
        Navigator.of(context).pop();
        widget.onPosted?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isAnnouncement
                        ? '¡Noticia publicada en c/${widget.community.slug}!'
                        : _showInFeed
                            ? '¡Publicado en c/${widget.community.slug} y en el Feed!'
                            : '¡Publicado exclusivamente en c/${widget.community.slug}!',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPosting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al publicar: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catStyle = CommunityCategoryStyle.of(widget.community.category);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(color: colors.border.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 22,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Indicador de arrastre superior
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 8, bottom: 6),
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.subtext.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                // Cabecera única de la comunidad
                _buildCommunityHeader(colors, catStyle, isDark),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isAnnouncement)
                          _buildAnnouncementDestination(colors, catStyle)
                        else
                          _buildDestinationSelector(colors, catStyle),
                        const SizedBox(height: 12),

                        if (widget.community.newsEnabled &&
                            widget.community.canModerate) ...[
                          SwitchListTile.adaptive(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 8),
                            value: _isAnnouncement,
                            onChanged: (value) => setState(() {
                              _isAnnouncement = value;
                              if (value) _showInFeed = false;
                            }),
                            secondary: Icon(Icons.campaign_rounded,
                                color: colors.primary),
                            title: const Text('Publicar como noticia'),
                            subtitle: const Text(
                                'Aparecerá en la pestaña Noticias de la comunidad'),
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Normas de la comunidad (colapsable)
                        if (widget.community.rules != null &&
                            widget.community.rules!.trim().isNotEmpty) ...[
                          _buildRulesAccordion(colors, isDark),
                          const SizedBox(height: 12),
                        ],

                        // Área de redacción con avatar del usuario
                        _buildEditorBox(colors),
                        const SizedBox(height: 12),

                        // Previsualización de imágenes adjuntas
                        if (_selectedImageBytes.isNotEmpty) ...[
                          _buildImageAttachmentsList(colors, isDark),
                          const SizedBox(height: 12),
                        ],
                        if (_selectedVideo != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: colors.cardElevated,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(children: [
                              Icon(Icons.video_file_rounded,
                                  color: colors.primary),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _selectedVideo!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: colors.text,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Quitar vídeo',
                                onPressed: () =>
                                    setState(() => _selectedVideo = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ]),
                          ),
                        ],

                        // Editor de encuesta si está activada
                        if (_hasPoll) ...[
                          _buildPollEditor(colors, isDark),
                          const SizedBox(height: 12),
                        ],

                        // Barra de herramientas inferiores
                        _buildToolbar(colors),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: _buildSubmitButton(colors),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Cabecera con branding de la comunidad y botón cerrar
  Widget _buildCommunityHeader(
    AppColors colors,
    CommunityCategoryStyle catStyle,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.border.withValues(alpha: 0.35)),
        ),
      ),
      child: Row(
        children: [
          // Avatar de la comunidad con gradiente
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: catStyle.gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: CircleAvatar(
              radius: 20,
              backgroundColor: isDark ? const Color(0xFF1E2433) : Colors.white,
              backgroundImage: (widget.community.avatarUrl != null &&
                      widget.community.avatarUrl!.isNotEmpty)
                  ? NetworkImage(
                      UrlHelper.fixMediaUrl(widget.community.avatarUrl!))
                  : null,
              child: (widget.community.avatarUrl == null ||
                      widget.community.avatarUrl!.isEmpty)
                  ? Icon(catStyle.icon,
                      size: 20, color: catStyle.gradient.first)
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          // Nombre y Slug
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.community.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: catStyle.gradient.first.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        catStyle.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: catStyle.gradient.first,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'c/${widget.community.slug}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.subtext,
                  ),
                ),
              ],
            ),
          ),
          // Botón cerrar
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close_rounded, color: colors.subtext, size: 22),
            visualDensity: VisualDensity.compact,
            tooltip: 'Cancelar',
          ),
        ],
      ),
    );
  }

  /// Selector de destino exclusivo: Solo Comunidad vs Comunidad + Feed
  Widget _buildDestinationSelector(
    AppColors colors,
    CommunityCategoryStyle catStyle,
  ) {
    final accent = catStyle.gradient.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.hub_rounded, size: 15, color: accent),
            const SizedBox(width: 7),
            Text(
              'Destino',
              style: TextStyle(
                color: colors.text,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              'c/${widget.community.slug}',
              style: TextStyle(color: colors.subtext, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildDestinationChoice(
                  label: 'Solo en comunidad',
                  icon: Icons.groups_outlined,
                  selected: !_showInFeed,
                  accent: accent,
                  onTap: () => setState(() => _showInFeed = false),
                ),
              ),
              Expanded(
                child: _buildDestinationChoice(
                  label: 'Comunidad + Feed',
                  icon: Icons.public_rounded,
                  selected: _showInFeed,
                  accent: accent,
                  onTap: () => setState(() => _showInFeed = true),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _showInFeed
              ? 'También aparecerá en Inicio con la etiqueta de la comunidad.'
              : 'Solo la verán los miembros de esta comunidad.',
          style: TextStyle(color: colors.subtext, fontSize: 11.5),
        ),
      ],
    );
  }

  Widget _buildAnnouncementDestination(
    AppColors colors,
    CommunityCategoryStyle catStyle,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.campaign_rounded, color: catStyle.gradient.first),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Solo en Noticias',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'No aparecerá en el feed ni en Publicaciones.',
                  style: TextStyle(color: colors.subtext, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDestinationChoice({
    required String label,
    required IconData icon,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    return Material(
      color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon,
                      size: 18, color: selected ? accent : colors.subtext),
                  const Spacer(),
                  if (selected)
                    Icon(Icons.check_circle_rounded, size: 17, color: accent),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 2,
                softWrap: true,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  color: selected ? colors.text : colors.subtext,
                  fontSize: 12,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Acordeón de normas de la comunidad
  Widget _buildRulesAccordion(AppColors colors, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _showRules,
          onExpansionChanged: (v) => setState(() => _showRules = v),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          leading: const Icon(Icons.rule_rounded,
              size: 18, color: Color(0xFFEAB308)),
          title: Text(
            'Normas de c/${widget.community.slug}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.text,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Text(
              widget.community.rules ?? '',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: colors.subtext,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cuadro principal de redacción
  Widget _buildEditorBox(AppColors colors) {
    final avatar = widget.currentUser?.avatarUrl ?? '';
    final username = widget.currentUser?.username ?? 'Tú';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Autor info
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: colors.primary.withValues(alpha: 0.15),
                backgroundImage: (_isAnonymous || avatar.isEmpty)
                    ? null
                    : NetworkImage(UrlHelper.fixMediaUrl(avatar)),
                child: (_isAnonymous || avatar.isEmpty)
                    ? Icon(
                        _isAnonymous
                            ? Icons.masks_rounded
                            : Icons.person_rounded,
                        size: 16,
                        color:
                            _isAnonymous ? Colors.purpleAccent : colors.primary,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isAnonymous ? 'Publicando en Anónimo' : username,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _isAnonymous ? Colors.purpleAccent : colors.text,
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _textCtrl,
                builder: (context, value, _) => Text(
                  '${value.text.length}/2000',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: value.text.length > 1900
                        ? Colors.orangeAccent
                        : colors.subtext,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Campo de texto con auto-expand
          TextField(
            controller: _textCtrl,
            focusNode: _focusNode,
            maxLength: 2000,
            maxLines: null,
            minLines: 3,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.45,
              color: colors.text,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              counterText: '',
              contentPadding: EdgeInsets.zero,
              hintText: _showInFeed
                  ? 'Escribe tu publicación para c/${widget.community.slug} (aparecerá en el Inicio de todos con la insignia de la comunidad)...'
                  : 'Comparte algo exclusivamente con los miembros de c/${widget.community.slug}...',
              hintStyle: TextStyle(
                fontSize: 13.5,
                color: colors.subtext.withValues(alpha: 0.7),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Lista de imágenes adjuntas en miniatura
  Widget _buildImageAttachmentsList(AppColors colors, bool isDark) {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _selectedImageBytes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (ctx, index) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  _selectedImageBytes[index],
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => _removeImage(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black87,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Editor de encuestas
  Widget _buildPollEditor(AppColors colors, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: const Color(0xFF3B82F6).withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.poll_rounded,
                  size: 18, color: Color(0xFF3B82F6)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Encuesta de la comunidad',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _hasPoll = false),
                child: const Icon(Icons.close_rounded,
                    size: 18, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _pollQuestionCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Pregunta de la encuesta...',
              filled: true,
              fillColor: isDark ? const Color(0xFF131722) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: colors.border),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < _pollOptionCtrls.length; i++) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextField(
                controller: _pollOptionCtrls[i],
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Opción ${i + 1}',
                  filled: true,
                  fillColor: isDark ? const Color(0xFF131722) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: colors.border),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Barra de herramientas (imágenes, encuestas, anónimo)
  Widget _buildToolbar(AppColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          // Botón agregar imagen
          _ToolbarActionBtn(
            icon: Icons.photo_library_outlined,
            label: _selectedImages.isEmpty
                ? 'Fotos'
                : '${_selectedImages.length}/4',
            isActive: _selectedImages.isNotEmpty,
            onTap: _pickImages,
            colors: colors,
          ),
          const SizedBox(width: 8),
          _ToolbarActionBtn(
            icon: Icons.videocam_outlined,
            label: _selectedVideo == null ? 'Vídeo' : 'Vídeo listo',
            isActive: _selectedVideo != null,
            onTap: _pickVideo,
            colors: colors,
          ),
          const SizedBox(width: 8),

          // Botón agregar encuesta
          _ToolbarActionBtn(
            icon: Icons.poll_outlined,
            label: 'Encuesta',
            isActive: _hasPoll,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _hasPoll = !_hasPoll);
            },
            colors: colors,
          ),
          const Spacer(),

          // Toggle anónimo rápido
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _isAnonymous = !_isAnonymous);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: _isAnonymous
                    ? Colors.purple.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _isAnonymous
                      ? Colors.purpleAccent
                      : colors.border.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isAnonymous ? Icons.masks_rounded : Icons.masks_outlined,
                    size: 15,
                    color: _isAnonymous ? Colors.purpleAccent : colors.subtext,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Anónimo',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color:
                          _isAnonymous ? Colors.purpleAccent : colors.subtext,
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

  /// Botón principal con gradiente y texto contextual
  Widget _buildSubmitButton(
    AppColors colors,
  ) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _textCtrl,
        _pollQuestionCtrl,
        ..._pollOptionCtrls,
      ]),
      builder: (context, _) {
        final validPollOptions = _pollOptionCtrls
            .where((controller) => controller.text.trim().isNotEmpty)
            .length;
        final canSubmit = _textCtrl.text.trim().isNotEmpty ||
            _selectedImages.isNotEmpty ||
            _selectedVideo != null ||
            (_hasPoll &&
                _pollQuestionCtrl.text.trim().isNotEmpty &&
                validPollOptions >= 2);
        return SizedBox(
          width: double.infinity,
          height: 50,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: canSubmit ? colors.primaryGradient : null,
              color: canSubmit ? null : colors.border.withValues(alpha: 0.4),
              boxShadow: canSubmit
                  ? [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.18),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: ElevatedButton(
              onPressed: _isPosting || !canSubmit ? null : _submitPost,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: _isPosting
                  ? SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(colors.onPrimary),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.send_rounded,
                            size: 18, color: colors.onPrimary),
                        const SizedBox(width: 8),
                        Text(
                          _isAnnouncement
                              ? 'Publicar noticia'
                              : _showInFeed
                                  ? 'Publicar en comunidad y feed'
                                  : 'Publicar solo en la comunidad',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: colors.onPrimary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Botón pequeño para la barra de herramientas
class _ToolbarActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final AppColors colors;

  const _ToolbarActionBtn({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isActive
              ? colors.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? colors.primary : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? colors.primary : colors.subtext,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isActive ? colors.primary : colors.subtext,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
