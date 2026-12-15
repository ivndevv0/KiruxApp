import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';

enum DrawingTool {
  pen,
  neon,
  marker,
  spray,
  pixel,
  eraser,
}

enum StickerShape {
  none,
  circleBadge,
  speechBubble,
  star,
  heart,
  banner,
  borderOutline,
}

class StickerCreatorScreen extends StatefulWidget {
  const StickerCreatorScreen({super.key});

  @override
  State<StickerCreatorScreen> createState() => _StickerCreatorScreenState();
}

class _StickerCreatorScreenState extends State<StickerCreatorScreen> {
  final GlobalKey _canvasKey = GlobalKey();

  final List<_Stroke> _strokes = [];
  final List<_Stroke> _redoStrokes = [];
  _Stroke? _currentStroke;

  DrawingTool _selectedTool = DrawingTool.pen;
  Color _selectedColor = const Color(0xFF00C853);
  double _strokeWidth = 6.0;
  bool _enableGlowBorder = false;

  int _bgMode = 0;
  ui.Image? _bgUiImage;
  bool _cropToFill = false;
  double _bgCropScale = 1;
  Offset _bgCropOffset = Offset.zero;

  final List<_InteractiveItem> _items = [];
  int? _selectedItemIndex;

  bool _isSubmitting = false;
  double _uploadProgress = 0;

  static const List<Color> _palette = [
    Color(0xFF00C853),
    Color(0xFF00E676),
    Color(0xFF00E5FF),
    Color(0xFF3B82F6),
    Color(0xFFA855F7),
    Color(0xFFEC4899),
    Color(0xFFEF4444),
    Color(0xFFF97316),
    Color(0xFFFFD700),
    Color(0xFFFFFFFF),
    Color(0xFF1E293B),
    Color(0xFF000000),
  ];

  static const List<String> _memeBadges = [
    '👑 KIRUX',
    '🔥 BASED',
    '⚡ GOAT',
    '✨ TOP',
    '💀 LMAO',
    '🚀 100',
    '💎 VIP',
    '👀 POV',
    '❤️ AMOR',
    '🛡️ MOD'
  ];

  static const List<String> _categorizedEmojis = [
    '🔥',
    '💀',
    '❤️',
    '😂',
    '😎',
    '🎉',
    '⚡',
    '👀',
    '✨',
    '👑',
    '👍',
    '🚀',
    '💯',
    '🥳',
    '🤯',
    '🤩',
    '😻',
    '👾',
    '🎮',
    '🍕',
    '🌮',
    '🍿',
    '🧁',
    '🏆',
    '🎯',
    '💰',
    '🌟',
    '💥',
    '🛸',
    '🤖',
    '🦾',
    '🌈',
    '🍭',
    '💣',
    '⭐',
    '🎈'
  ];

  @override
  void dispose() {
    _bgUiImage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final canUndo = _strokes.isNotEmpty || _items.isNotEmpty;
    final canRedo = _redoStrokes.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111827),
        elevation: 0,
        leading: IconButton(
          icon:
              const AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                gradient: colors.primaryGradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'STUDIO',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Stickers',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: Colors.white),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: AdaptiveIcon(Icons.undo_rounded,
                color: canUndo ? Colors.white : Colors.white24),
            tooltip: 'Deshacer',
            onPressed: canUndo ? _undo : null,
          ),
          IconButton(
            icon: AdaptiveIcon(Icons.redo_rounded,
                color: canRedo ? Colors.white : Colors.white24),
            tooltip: 'Rehacer',
            onPressed: canRedo ? _redo : null,
          ),
          IconButton(
            icon:
                const AdaptiveIcon(Icons.delete_sweep_rounded, color: Colors.redAccent),
            tooltip: 'Limpiar lienzo',
            onPressed: _confirmClear,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, left: 4),
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _openSubmitDialog,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const AdaptiveIcon(Icons.check_circle_rounded, size: 16),
              label: const Text('Exportar',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C853),
                foregroundColor: Colors.black,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF111827),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _headerToolPill(
                    icon: _bgMode == 0
                        ? Icons.grid_view_rounded
                        : _bgMode == 1
                            ? Icons.square_outlined
                            : _bgMode == 2
                                ? Icons.dark_mode_rounded
                                : Icons.color_lens_rounded,
                    label: _bgMode == 0
                        ? 'Transparente'
                        : _bgMode == 1
                            ? 'Fondo Blanco'
                            : _bgMode == 2
                                ? 'Fondo Oscuro'
                                : 'Fondo Neón',
                    onTap: _toggleBgMode,
                    active: _bgMode != 0,
                  ),
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.auto_awesome_rounded,
                    label: _enableGlowBorder
                        ? 'Borde Sticker ON'
                        : 'Borde Sticker',
                    onTap: () =>
                        setState(() => _enableGlowBorder = !_enableGlowBorder),
                    active: _enableGlowBorder,
                    activeColor: Colors.amberAccent,
                  ),
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.add_photo_alternate_rounded,
                    label: 'Foto / Imagen',
                    onTap: _pickImageBackground,
                  ),
                  if (_bgUiImage != null) ...[
                    const SizedBox(width: 8),
                    _headerToolPill(
                      icon: Icons.crop_rounded,
                      label: 'Ajustar recorte',
                      onTap: _openCropControls,
                      active: _cropToFill,
                    ),
                    const SizedBox(width: 8),
                    _headerToolPill(
                      icon: Icons.auto_fix_high_rounded,
                      label: 'Quitar fondo',
                      onTap: _removeSampledBackground,
                    ),
                  ],
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.movie_creation_outlined,
                    label: 'Importar GIF',
                    onTap: _pickAndSubmitGif,
                  ),
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.title_rounded,
                    label: 'Texto',
                    onTap: _showAddTextModal,
                  ),
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.category_rounded,
                    label: 'Formas & Memes',
                    onTap: _showShapesAndMemesModal,
                  ),
                  const SizedBox(width: 8),
                  _headerToolPill(
                    icon: Icons.emoji_emotions_rounded,
                    label: 'Emojis',
                    onTap: _showEmojiPickerModal,
                  ),
                ],
              ),
            ),
          ),
          if (_isSubmitting)
            LinearProgressIndicator(
              value: _uploadProgress > 0 ? _uploadProgress : null,
              minHeight: 2,
              color: const Color(0xFF00E676),
              backgroundColor: const Color(0xFF1E293B),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF00C853).withValues(alpha: 0.15),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.8),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: RepaintBoundary(
                        key: _canvasKey,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _BackgroundPainter(_bgMode),
                              ),
                            ),
                            Positioned.fill(
                              child: GestureDetector(
                                onPanStart: _onPanStart,
                                onPanUpdate: _onPanUpdate,
                                onPanEnd: _onPanEnd,
                                child: CustomPaint(
                                  painter: _StickerCanvasPainter(
                                    strokes: _strokes,
                                    currentStroke: _currentStroke,
                                    bgImage: _bgUiImage,
                                    cropToFill: _cropToFill,
                                    bgCropScale: _bgCropScale,
                                    bgCropOffset: _bgCropOffset,
                                    enableGlowBorder: _enableGlowBorder,
                                  ),
                                  size: Size.infinite,
                                ),
                              ),
                            ),
                            ..._items.asMap().entries.map((entry) {
                              final index = entry.key;
                              final item = entry.value;
                              return Positioned(
                                left: item.offset.dx,
                                top: item.offset.dy,
                                child: GestureDetector(
                                  onPanUpdate: (details) {
                                    setState(() {
                                      item.offset += details.delta;
                                      _selectedItemIndex = index;
                                    });
                                  },
                                  onTap: () {
                                    setState(() {
                                      _selectedItemIndex =
                                          (_selectedItemIndex == index)
                                              ? null
                                              : index;
                                    });
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: _selectedItemIndex == index
                                            ? const Color(0xFF00E676)
                                            : Colors.transparent,
                                        width: 1.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        item.buildWidget(),
                                        if (_selectedItemIndex == index)
                                          Positioned(
                                            top: -12,
                                            right: -12,
                                            child: GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  _items.removeAt(index);
                                                  _selectedItemIndex = null;
                                                });
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(3),
                                                decoration: const BoxDecoration(
                                                  color: Colors.red,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const AdaptiveIcon(
                                                    Icons.close_rounded,
                                                    size: 14,
                                                    color: Colors.white),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF111827),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black54,
                    blurRadius: 20,
                    offset: Offset(0, -5)),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _brushToolChip(
                        tool: DrawingTool.pen,
                        icon: Icons.edit_rounded,
                        label: 'Pincel',
                      ),
                      const SizedBox(width: 8),
                      _brushToolChip(
                        tool: DrawingTool.neon,
                        icon: Icons.flare_rounded,
                        label: 'Neón Glow',
                      ),
                      const SizedBox(width: 8),
                      _brushToolChip(
                        tool: DrawingTool.marker,
                        icon: Icons.brush_rounded,
                        label: 'Rotulador',
                      ),
                      const SizedBox(width: 8),
                      _brushToolChip(
                        tool: DrawingTool.spray,
                        icon: Icons.grain_rounded,
                        label: 'Spray',
                      ),
                      const SizedBox(width: 8),
                      _brushToolChip(
                        tool: DrawingTool.pixel,
                        icon: Icons.crop_square_rounded,
                        label: 'Pixel',
                      ),
                      const SizedBox(width: 8),
                      _brushToolChip(
                        tool: DrawingTool.eraser,
                        icon: Icons.auto_fix_high_rounded,
                        label: 'Borrador',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      child: Container(
                        width: _strokeWidth.clamp(4, 24),
                        height: _strokeWidth.clamp(4, 24),
                        decoration: BoxDecoration(
                          color: _selectedTool == DrawingTool.eraser
                              ? Colors.white70
                              : _selectedColor,
                          shape: BoxShape.circle,
                          boxShadow: _selectedTool == DrawingTool.neon
                              ? [
                                  BoxShadow(
                                      color: _selectedColor, blurRadius: 10)
                                ]
                              : null,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: const Color(0xFF00C853),
                          inactiveTrackColor: Colors.white12,
                          thumbColor: const Color(0xFF00E676),
                          trackHeight: 3,
                        ),
                        child: Slider(
                          value: _strokeWidth,
                          min: 2.0,
                          max: 32.0,
                          onChanged: (v) => setState(() => _strokeWidth = v),
                        ),
                      ),
                    ),
                    Text(
                      '${_strokeWidth.toInt()}px',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                if (_selectedTool != DrawingTool.eraser)
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _palette.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final color = _palette[i];
                        final isSelected = _selectedColor == color;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedColor = color),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: isSelected ? 38 : 30,
                            height: isSelected ? 38 : 30,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    isSelected ? Colors.white : Colors.white24,
                                width: isSelected ? 3 : 1,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                          color: color.withValues(alpha: 0.8),
                                          blurRadius: 12)
                                    ]
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onPanStart(DragStartDetails details) {
    _redoStrokes.clear();
    final point = _DrawingPoint(
      offset: details.localPosition,
      color: _selectedColor,
      width: _strokeWidth,
      tool: _selectedTool,
    );
    _currentStroke = _Stroke(tool: _selectedTool, points: [point]);
    setState(() {});
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_currentStroke == null) return;
    final point = _DrawingPoint(
      offset: details.localPosition,
      color: _selectedColor,
      width: _strokeWidth,
      tool: _selectedTool,
    );
    _currentStroke!.points.add(point);
    setState(() {});
  }

  void _onPanEnd(DragEndDetails details) {
    if (_currentStroke != null) {
      _strokes.add(_currentStroke!);
      _currentStroke = null;
      setState(() {});
    }
  }

  void _undo() {
    if (_strokes.isNotEmpty) {
      setState(() {
        _redoStrokes.add(_strokes.removeLast());
      });
    } else if (_items.isNotEmpty) {
      setState(() => _items.removeLast());
    }
  }

  void _redo() {
    if (_redoStrokes.isNotEmpty) {
      setState(() {
        _strokes.add(_redoStrokes.removeLast());
      });
    }
  }

  void _confirmClear() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            AdaptiveIcon(Icons.delete_forever_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('¿Limpiar lienzo?',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'Se borrarán todos los trazos, textos y elementos del sticker actual.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _strokes.clear();
                _redoStrokes.clear();
                _items.clear();
                _bgUiImage?.dispose();
                _bgUiImage = null;
                _selectedItemIndex = null;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Limpiar todo'),
          ),
        ],
      ),
    );
  }

  void _toggleBgMode() {
    setState(() {
      _bgMode = (_bgMode + 1) % 4;
    });
  }

  Future<void> _pickImageBackground() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1024,
        targetHeight: 1024,
      );
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _bgUiImage?.dispose();
          _bgUiImage = frame.image;
          _cropToFill = false;
          _bgCropScale = 1;
          _bgCropOffset = Offset.zero;
        });
      } else {
        frame.image.dispose();
      }
    }
  }

  Future<void> _openCropControls() async {
    if (_bgUiImage == null) return;
    var scale = _bgCropScale;
    var offset = _bgCropOffset;
    var cropToFill = _cropToFill;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF111827),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Ajustar imagen',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text(
                    'Recorta, amplía y centra la foto dentro del sticker.',
                    style: TextStyle(color: Colors.white60)),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: cropToFill,
                  title: const Text('Rellenar el lienzo',
                      style: TextStyle(color: Colors.white)),
                  subtitle: const Text(
                      'Recorta el sobrante para cubrir el cuadrado.',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                  onChanged: (value) {
                    setSheetState(() => cropToFill = value);
                    setState(() => _cropToFill = value);
                  },
                ),
                Text('Zoom ${scale.toStringAsFixed(1)}×',
                    style: const TextStyle(color: Colors.white70)),
                Slider(
                  value: scale,
                  min: 1,
                  max: 3,
                  divisions: 20,
                  onChanged: (value) {
                    setSheetState(() => scale = value);
                    setState(() => _bgCropScale = value);
                  },
                ),
                const Text('Posición horizontal',
                    style: TextStyle(color: Colors.white70)),
                Slider(
                  value: offset.dx.clamp(-1.0, 1.0),
                  min: -1,
                  max: 1,
                  onChanged: (value) {
                    setSheetState(() => offset = Offset(value, offset.dy));
                    setState(() => _bgCropOffset = offset);
                  },
                ),
                const Text('Posición vertical',
                    style: TextStyle(color: Colors.white70)),
                Slider(
                  value: offset.dy.clamp(-1.0, 1.0),
                  min: -1,
                  max: 1,
                  onChanged: (value) {
                    setSheetState(() => offset = Offset(offset.dx, value));
                    setState(() => _bgCropOffset = offset);
                  },
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(sheetContext),
                  icon: const AdaptiveIcon(Icons.check_rounded),
                  label: const Text('Aplicar recorte'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _removeSampledBackground() async {
    final image = _bgUiImage;
    if (image == null) return;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw Exception('No se pudo leer la imagen.');
      if (!mounted) return;
      final pixels = Uint8List.fromList(data.buffer.asUint8List());
      final width = image.width;
      final height = image.height;
      final count = width * height;
      var sampledColor = Color.fromARGB(255, pixels[0], pixels[1], pixels[2]);
      var tolerance = 38.0;
      final settings = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Quitar el fondo'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                    'Toca el color del fondo. Se quitarán las zonas parecidas conectadas con los bordes.'),
                const SizedBox(height: 12),
                SizedBox(
                  width: 240,
                  height: 200,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scale = math.min(constraints.maxWidth / width,
                          constraints.maxHeight / height);
                      final drawnWidth = width * scale;
                      final drawnHeight = height * scale;
                      final left = (constraints.maxWidth - drawnWidth) / 2;
                      final top = (constraints.maxHeight - drawnHeight) / 2;
                      return GestureDetector(
                        onTapDown: (details) {
                          final x = ((details.localPosition.dx - left) / scale)
                              .floor()
                              .clamp(0, width - 1);
                          final y = ((details.localPosition.dy - top) / scale)
                              .floor()
                              .clamp(0, height - 1);
                          final offset = (y * width + x) * 4;
                          setDialogState(() => sampledColor = Color.fromARGB(
                                255,
                                pixels[offset],
                                pixels[offset + 1],
                                pixels[offset + 2],
                              ));
                        },
                        child: Stack(
                          children: [
                            Positioned.fill(
                                child: CustomPaint(
                                    painter: _BackgroundPainter(0))),
                            Center(
                                child: SizedBox(
                                    width: drawnWidth,
                                    height: drawnHeight,
                                    child: RawImage(
                                        image: image, fit: BoxFit.fill))),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(
                      child:
                          Text('Tolerancia', style: TextStyle(fontSize: 13))),
                  Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                          color: sampledColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black26))),
                ]),
                Slider(
                  value: tolerance,
                  min: 10,
                  max: 90,
                  divisions: 16,
                  label: tolerance.round().toString(),
                  onChanged: (value) => setDialogState(() => tolerance = value),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar')),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext,
                    {'color': sampledColor, 'tolerance': tolerance}),
                child: const Text('Quitar fondo'),
              ),
            ],
          ),
        ),
      );
      if (settings == null) return;
      sampledColor = settings['color'] as Color;
      tolerance = settings['tolerance'] as double;
      final visited = Uint8List(count);
      final stack = Int32List(count);
      var stackSize = 0;

      bool isBackground(int pixelIndex) {
        final offset = pixelIndex * 4;
        final red = (sampledColor.r * 255).round();
        final green = (sampledColor.g * 255).round();
        final blue = (sampledColor.b * 255).round();
        return (pixels[offset] - red).abs() <= tolerance &&
            (pixels[offset + 1] - green).abs() <= tolerance &&
            (pixels[offset + 2] - blue).abs() <= tolerance;
      }

      void add(int pixelIndex) {
        if (pixelIndex < 0 ||
            pixelIndex >= count ||
            visited[pixelIndex] != 0 ||
            !isBackground(pixelIndex)) {
          return;
        }
        visited[pixelIndex] = 1;
        stack[stackSize++] = pixelIndex;
      }

      for (var x = 0; x < width; x++) {
        add(x);
        add((height - 1) * width + x);
      }
      for (var y = 0; y < height; y++) {
        add(y * width);
        add(y * width + width - 1);
      }
      while (stackSize > 0) {
        final current = stack[--stackSize];
        final x = current % width;
        if (x > 0) add(current - 1);
        if (x + 1 < width) add(current + 1);
        if (current >= width) add(current - width);
        if (current + width < count) add(current + width);
      }
      for (var index = 0; index < count; index++) {
        if (visited[index] == 0) continue;
        final offset = index * 4;
        pixels[offset] = 0;
        pixels[offset + 1] = 0;
        pixels[offset + 2] = 0;
        pixels[offset + 3] = 0;
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        pixels,
        width,
        height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final result = await completer.future;
      if (!mounted) {
        result.dispose();
        return;
      }
      setState(() {
        _bgUiImage?.dispose();
        _bgUiImage = result;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Fondo eliminado. Revisa los bordes antes de exportar.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo quitar el fondo: $error')),
        );
      }
    }
  }

  Future<void> _pickAndSubmitGif() async {
    try {
      final picked = await ImagePicker().pickMedia();
      if (picked == null) return;
      final fileLength = await picked.length();
      if (fileLength > 12 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'El GIF supera el límite de 12 MB. Reduce su tamaño e inténtalo de nuevo.')),
          );
        }
        return;
      }
      final bytes = await picked.readAsBytes();
      final signature =
          bytes.length >= 6 ? String.fromCharCodes(bytes.take(6)) : '';
      if (!signature.startsWith('GIF87a') && !signature.startsWith('GIF89a')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('El archivo elegido no es un GIF animado.')),
          );
        }
        return;
      }
      final metadata = await _askGifMetadata(bytes);
      if (metadata == null) return;
      await _uploadAndSubmit(
        bytes,
        metadata['name'] ?? 'Sticker animado',
        metadata['tags'] ?? 'animado, kirux',
        stickerType: 'animated',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo importar el GIF: $error')),
        );
      }
    }
  }

  Future<Map<String, String>?> _askGifMetadata(Uint8List bytes) async {
    final nameCtrl = TextEditingController(text: 'Mi sticker animado');
    final tagsCtrl = TextEditingController(text: 'animado, kirux');
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Publicar sticker animado'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                height: 120, child: Image.memory(bytes, fit: BoxFit.contain)),
            TextField(
                controller: nameCtrl,
                maxLength: 50,
                decoration: const InputDecoration(labelText: 'Nombre')),
            TextField(
                controller: tagsCtrl,
                maxLength: 120,
                decoration: const InputDecoration(
                    labelText: 'Etiquetas separadas por coma')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'name': nameCtrl.text.trim(),
              'tags': tagsCtrl.text.trim(),
            }),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    tagsCtrl.dispose();
    return result;
  }

  Future<void> _showAddTextModal() async {
    final textCtrl = TextEditingController();
    Color textColor = Colors.white;
    Color bgTagColor = const Color(0xFF00C853);
    bool useTagBg = true;

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Añadir Texto al Sticker',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: textCtrl,
                autofocus: true,
                style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Ej: ¡QUÉ NIVEL!',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Fondo resaltado',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                  Switch(
                    value: useTagBg,
                    activeThumbColor: const Color(0xFF00C853),
                    onChanged: (v) => setModalState(() => useTagBg = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Color de texto',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _palette.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => setModalState(() => textColor = _palette[i]),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _palette[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: textColor == _palette[i]
                              ? Colors.white
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  final text = textCtrl.text.trim();
                  if (text.isNotEmpty) {
                    setState(() {
                      _items.add(_TextItem(
                        text: text,
                        textColor: textColor,
                        bgColor: useTagBg ? bgTagColor : Colors.transparent,
                        offset: const Offset(40, 60),
                        fontSize: 24,
                      ));
                    });
                  }
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C853),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Insertar Texto',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShapesAndMemesModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stickers Rápidos & Memes',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 17),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _memeBadges.map((badge) {
                return ActionChip(
                  label: Text(badge,
                      style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                          fontSize: 13)),
                  backgroundColor: const Color(0xFF00E676),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  onPressed: () {
                    setState(() {
                      _items.add(_TextItem(
                        text: badge,
                        textColor: Colors.black,
                        bgColor: const Color(0xFF00E676),
                        offset: const Offset(50, 80),
                        fontSize: 20,
                      ));
                    });
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showEmojiPickerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Elige un Emoji para el Sticker',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 17),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: _categorizedEmojis.length,
                itemBuilder: (context, i) {
                  final emoji = _categorizedEmojis[i];
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _items.add(_EmojiItem(
                          emoji: emoji,
                          offset: const Offset(80, 80),
                          size: 48,
                        ));
                      });
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child:
                            Text(emoji, style: const TextStyle(fontSize: 26)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSubmitDialog() async {
    final boundary =
        _canvasKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final pngBytes = byteData?.buffer.asUint8List();
    image.dispose();
    if (pngBytes == null) return;

    if (!mounted) return;
    final titleCtrl = TextEditingController(text: 'Mi Sticker');
    final tagsCtrl = TextEditingController(text: 'divertido, kirux');

    final shouldSubmit = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF111827),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Publicar Sticker en Kirux',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF00C853), width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      Positioned.fill(
                          child: CustomPaint(painter: _BackgroundPainter(0))),
                      Positioned.fill(
                          child: Image.memory(pngBytes, fit: BoxFit.contain)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: titleCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Nombre del sticker',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF1E293B),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tagsCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Etiquetas (separadas por coma)',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF1E293B),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const AdaptiveIcon(Icons.send_rounded, size: 18),
              label: const Text('Enviar a moderación / biblioteca'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C853),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final tags = tagsCtrl.text.trim();
    titleCtrl.dispose();
    tagsCtrl.dispose();
    if (shouldSubmit == true) {
      await _uploadAndSubmit(pngBytes, title, tags);
    }
  }

  Future<void> _uploadAndSubmit(
      Uint8List stickerBytes, String title, String tagsStr,
      {String stickerType = 'drawing'}) async {
    setState(() {
      _isSubmitting = true;
      _uploadProgress = 0;
    });
    try {
      if (stickerBytes.isEmpty) {
        throw const MediaUploadException('El sticker no contiene datos.');
      }
      if (stickerBytes.lengthInBytes > 12 * 1024 * 1024) {
        throw const MediaUploadException(
            'El archivo supera el límite de 12 MB. Reduce su tamaño e inténtalo de nuevo.');
      }
      final publicUrl = await ApiService.uploadSticker(
        stickerBytes,
        throwOnError: true,
        onSendProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          final progress = (sent / total).clamp(0.0, 1.0);
          if ((progress * 100).round() != (_uploadProgress * 100).round()) {
            setState(() => _uploadProgress = progress);
          }
        },
      );
      if (publicUrl == null || publicUrl.isEmpty) {
        throw Exception(
            'No se pudo subir la imagen del sticker a Kirux Storage.');
      }

      final tagsList = tagsStr
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      await ApiService.submitStickerReview(
        url: publicUrl,
        type: stickerType,
        name: title.isNotEmpty ? title : 'Sticker',
        tags: tagsList,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const AdaptiveIcon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(stickerType == 'animated'
                      ? '¡GIF enviado a revisión con éxito! 🎉'
                      : '¡Sticker enviado a revisión con éxito! 🎉')),
            ],
          ),
          backgroundColor: const Color(0xFF00C853),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al enviar sticker: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _uploadProgress = 0;
        });
      }
    }
  }

  Widget _brushToolChip(
      {required DrawingTool tool,
      required IconData icon,
      required String label}) {
    final isSelected = _selectedTool == tool;
    return GestureDetector(
      onTap: () => setState(() => _selectedTool = tool),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF00C853) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          boxShadow: isSelected
              ? [const BoxShadow(color: Color(0x6600C853), blurRadius: 10)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(icon,
                color: isSelected ? Colors.black : Colors.white70, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerToolPill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
    Color activeColor = const Color(0xFF00C853),
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? activeColor.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active
                ? activeColor.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(icon, color: active ? activeColor : Colors.white, size: 15),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? activeColor : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

abstract class _InteractiveItem {
  Offset offset;
  _InteractiveItem({required this.offset});
  Widget buildWidget();
}

class _TextItem extends _InteractiveItem {
  String text;
  Color textColor;
  Color bgColor;
  double fontSize;

  _TextItem({
    required this.text,
    required this.textColor,
    required this.bgColor,
    required super.offset,
    required this.fontSize,
  });

  @override
  Widget buildWidget() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6)],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w900,
          fontSize: fontSize,
          shadows: [
            Shadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 4),
          ],
        ),
      ),
    );
  }
}

class _EmojiItem extends _InteractiveItem {
  String emoji;
  double size;

  _EmojiItem({
    required this.emoji,
    required super.offset,
    required this.size,
  });

  @override
  Widget buildWidget() {
    return Text(
      emoji,
      style: TextStyle(fontSize: size),
    );
  }
}

class _DrawingPoint {
  final Offset offset;
  final Color color;
  final double width;
  final DrawingTool tool;

  _DrawingPoint({
    required this.offset,
    required this.color,
    required this.width,
    required this.tool,
  });
}

class _Stroke {
  final DrawingTool tool;
  final List<_DrawingPoint> points;

  _Stroke({required this.tool, required this.points});
}

class _BackgroundPainter extends CustomPainter {
  final int bgMode;
  _BackgroundPainter(this.bgMode);

  @override
  void paint(Canvas canvas, Size size) {
    if (bgMode == 1) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    } else if (bgMode == 2) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = const Color(0xFF080C14));
    } else if (bgMode == 3) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = const Color(0xFF051C10));
    } else {
      final paintLight = Paint()..color = const Color(0xFF1E293B);
      final paintDark = Paint()..color = const Color(0xFF141D2B);
      const cellSize = 16.0;

      for (double y = 0; y < size.height; y += cellSize) {
        for (double x = 0; x < size.width; x += cellSize) {
          final isEven =
              ((x / cellSize).floor() + (y / cellSize).floor()) % 2 == 0;
          canvas.drawRect(Rect.fromLTWH(x, y, cellSize, cellSize),
              isEven ? paintLight : paintDark);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter oldDelegate) =>
      oldDelegate.bgMode != bgMode;
}

class _StickerCanvasPainter extends CustomPainter {
  final List<_Stroke> strokes;
  final _Stroke? currentStroke;
  final ui.Image? bgImage;
  final bool cropToFill;
  final double bgCropScale;
  final Offset bgCropOffset;
  final bool enableGlowBorder;

  _StickerCanvasPainter({
    required this.strokes,
    required this.currentStroke,
    required this.bgImage,
    required this.cropToFill,
    required this.bgCropScale,
    required this.bgCropOffset,
    required this.enableGlowBorder,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (bgImage != null) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      final imageRect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2) +
            Offset(bgCropOffset.dx * size.width, bgCropOffset.dy * size.height),
        width: size.width * bgCropScale,
        height: size.height * bgCropScale,
      );
      paintImage(
        canvas: canvas,
        rect: imageRect,
        image: bgImage!,
        fit: cropToFill ? BoxFit.cover : BoxFit.contain,
      );
      canvas.restore();
    }

    for (final stroke in strokes) {
      _drawStroke(canvas, stroke);
    }

    if (currentStroke != null) {
      _drawStroke(canvas, currentStroke!);
    }

    if (enableGlowBorder) {
      final borderPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
        borderPaint,
      );
    }
  }

  void _drawStroke(Canvas canvas, _Stroke stroke) {
    if (stroke.points.isEmpty) return;

    switch (stroke.tool) {
      case DrawingTool.neon:
        _drawNeonStroke(canvas, stroke.points);
        break;
      case DrawingTool.spray:
        _drawSprayStroke(canvas, stroke.points);
        break;
      case DrawingTool.pixel:
        _drawPixelStroke(canvas, stroke.points);
        break;
      case DrawingTool.marker:
        _drawMarkerStroke(canvas, stroke.points);
        break;
      case DrawingTool.eraser:
        _drawEraserStroke(canvas, stroke.points);
        break;
      case DrawingTool.pen:
      default:
        _drawPenStroke(canvas, stroke.points);
        break;
    }
  }

  void _drawPenStroke(Canvas canvas, List<_DrawingPoint> points) {
    if (points.length == 1) {
      final p = points.first;
      canvas.drawCircle(p.offset, p.width / 2, Paint()..color = p.color);
      return;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final paint = Paint()
        ..color = p1.color
        ..strokeWidth = p1.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1.offset, p2.offset, paint);
    }
  }

  void _drawNeonStroke(Canvas canvas, List<_DrawingPoint> points) {
    if (points.length == 1) {
      final p = points.first;
      canvas.drawCircle(
        p.offset,
        p.width * 1.6,
        Paint()
          ..color = p.color.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(p.offset, p.width / 2, Paint()..color = Colors.white);
      return;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];

      final glowPaint = Paint()
        ..color = p1.color.withValues(alpha: 0.45)
        ..strokeWidth = p1.width * 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawLine(p1.offset, p2.offset, glowPaint);

      final basePaint = Paint()
        ..color = p1.color
        ..strokeWidth = p1.width * 1.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1.offset, p2.offset, basePaint);

      final corePaint = Paint()
        ..color = Colors.white
        ..strokeWidth = p1.width * 0.45
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1.offset, p2.offset, corePaint);
    }
  }

  void _drawMarkerStroke(Canvas canvas, List<_DrawingPoint> points) {
    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final paint = Paint()
        ..color = p1.color.withValues(alpha: 0.4)
        ..strokeWidth = p1.width * 1.5
        ..strokeCap = StrokeCap.square
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1.offset, p2.offset, paint);
    }
  }

  void _drawSprayStroke(Canvas canvas, List<_DrawingPoint> points) {
    final rand = math.Random(42);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in points) {
      paint.color = p.color.withValues(alpha: 0.7);
      final radius = p.width * 1.8;
      final density = (p.width * 1.5).toInt().clamp(6, 25);

      for (int i = 0; i < density; i++) {
        final angle = rand.nextDouble() * 2 * math.pi;
        final r = rand.nextDouble() * radius;
        final dx = p.offset.dx + r * math.cos(angle);
        final dy = p.offset.dy + r * math.sin(angle);
        final dotSize = rand.nextDouble() * 1.8 + 0.8;
        canvas.drawCircle(Offset(dx, dy), dotSize, paint);
      }
    }
  }

  void _drawPixelStroke(Canvas canvas, List<_DrawingPoint> points) {
    const pixelSize = 10.0;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in points) {
      paint.color = p.color;
      final snapX = (p.offset.dx / pixelSize).floor() * pixelSize;
      final snapY = (p.offset.dy / pixelSize).floor() * pixelSize;
      canvas.drawRect(Rect.fromLTWH(snapX, snapY, pixelSize, pixelSize), paint);
    }
  }

  void _drawEraserStroke(Canvas canvas, List<_DrawingPoint> points) {
    if (points.length == 1) {
      final p = points.first;
      canvas.drawCircle(
          p.offset, p.width * 1.5, Paint()..blendMode = BlendMode.clear);
      return;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final paint = Paint()
        ..blendMode = BlendMode.clear
        ..strokeWidth = p1.width * 2.5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1.offset, p2.offset, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
