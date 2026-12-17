import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../models/post/clip_model.dart';
import '../../services/api/clips_api.dart';
import '../../services/media/clip_music_service.dart';
import '../../widgets/common/adaptive_icon.dart';
import '../../widgets/media/clip_player.dart';

Future<bool?> openClipEditor(BuildContext context) async {
  try {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null || !context.mounted) return false;
    if (await file.length() > 300 * 1024 * 1024) {
      throw Exception('El vídeo debe ocupar menos de 300 MB.');
    }
    if (!context.mounted) return false;
    return Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ClipEditorScreen(file: file),
      fullscreenDialog: true,
    ));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir el vídeo: $e')),
      );
    }
    return false;
  }
}

class ClipEditorScreen extends StatefulWidget {
  final XFile file;
  const ClipEditorScreen({super.key, required this.file});

  @override
  State<ClipEditorScreen> createState() => _ClipEditorScreenState();
}

class _ClipEditorScreenState extends State<ClipEditorScreen> {
  static const List<Map<String, String>> _fontOptions = [
    {'id': 'default', 'label': 'Clásica'},
    {'id': 'bold', 'label': 'Gruesa'},
    {'id': 'serif', 'label': 'Serif'},
    {'id': 'mono', 'label': 'Mono'},
    {'id': 'rounded', 'label': 'Suave'},
    {'id': 'condensed', 'label': 'Espaciada'},
  ];

  static const List<int> _textColors = [
    0xFFFFFFFF,
    0xFF111111,
    0xFF10D466,
    0xFFFFD54F,
    0xFFFF5252,
    0xFF40C4FF,
    0xFFFF80AB,
    0xFFFF9100,
    0xFFB388FF,
  ];

  final _edit = ClipEdit();
  final _caption = TextEditingController();
  final _textDraftCtrl = TextEditingController();
  final _textFocus = FocusNode();
  final _musicQueryCtrl = TextEditingController();
  final _requestId =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}';

  int _duration = 0;
  int _positionMs = 0;
  int _musicDuration = 30000;
  bool _publishing = false;
  String _tool = '';

  // Inline text editor state
  ClipText? _editingText;
  int _draftColor = 0xFFFFFFFF;
  double _draftSize = 28.0;
  String _draftFont = 'default';

  // Inline music picker state
  List<ClipMusicTrack> _tracks = [];
  bool _musicLoading = false;
  String? _musicError;
  int _musicSearchGen = 0;
  String? _auditionTrackId;
  VideoPlayerController? _auditionPlayer;

  bool get _isPanelOpen => _tool.isNotEmpty;
  bool get _isEditingText => _tool == 'Texto';
  bool get _isTrimming => _tool == 'Recortar';
  bool get _isFraming => _tool == 'Encuadre';
  bool get _isPickingMusic => _tool == 'Música';

  @override
  void dispose() {
    _stopAudition();
    _caption.dispose();
    _textDraftCtrl.dispose();
    _textFocus.dispose();
    _musicQueryCtrl.dispose();
    super.dispose();
  }

  void _openTextEditor([ClipText? existing]) {
    if (existing == null && _edit.texts.length >= 8) return;
    _stopAudition();
    setState(() {
      _tool = 'Texto';
      _editingText = existing;
      _textDraftCtrl.text = existing?.text ?? '';
      _draftColor = existing?.color ?? 0xFFFFFFFF;
      _draftSize = existing?.size ?? 28.0;
      _draftFont = existing?.font ?? 'default';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _textFocus.requestFocus();
    });
  }

  void _commitTextEditor({bool delete = false}) {
    final value = _textDraftCtrl.text.trim();
    _textFocus.unfocus();
    setState(() {
      final target = _editingText;
      if (delete || value.isEmpty) {
        if (target != null) _edit.texts.remove(target);
      } else if (target != null) {
        target.text = value;
        target.color = _draftColor;
        target.size = _draftSize;
        target.font = _draftFont;
      } else {
        _edit.texts.add(ClipText(
          text: value,
          color: _draftColor,
          size: _draftSize,
          font: _draftFont,
        ));
      }
      _editingText = null;
      _textDraftCtrl.clear();
      _tool = '';
    });
  }

  void _toggleTool(String tool) {
    if (_publishing) return;
    if (_isEditingText && tool != 'Texto') {
      _commitTextEditor();
    }
    if (tool != 'Música') {
      _stopAudition();
    }
    if (tool == 'Texto') {
      if (_tool == 'Texto') {
        _commitTextEditor();
      } else {
        _openTextEditor();
      }
      return;
    }
    setState(() {
      _tool = _tool == tool ? '' : tool;
    });
    if (_tool == 'Música' && _tracks.isEmpty && !_musicLoading) {
      unawaited(_searchMusic());
    }
  }

  Future<void> _searchMusic() async {
    final gen = ++_musicSearchGen;
    setState(() {
      _musicLoading = true;
      _musicError = null;
    });
    try {
      final q = _musicQueryCtrl.text.trim();
      final results = q.isEmpty
          ? await ClipMusicService.recommended()
          : await ClipMusicService.search(q);
      if (!mounted || gen != _musicSearchGen) return;
      setState(() {
        _tracks = results;
        if (results.isEmpty) _musicError = 'No se encontraron canciones.';
      });
    } catch (_) {
      if (!mounted || gen != _musicSearchGen) return;
      setState(() {
        _musicError = 'No se pudo cargar la música. Inténtalo de nuevo.';
      });
    } finally {
      if (mounted && gen == _musicSearchGen) {
        setState(() => _musicLoading = false);
      }
    }
  }

  Future<void> _stopAudition() async {
    final prev = _auditionPlayer;
    _auditionPlayer = null;
    _auditionTrackId = null;
    if (prev != null) {
      try {
        await prev.dispose();
      } catch (_) {}
    }
  }

  Future<void> _toggleAudition(ClipMusicTrack track) async {
    if (_auditionTrackId == track.id) {
      await _stopAudition();
      if (mounted) setState(() {});
      return;
    }
    await _stopAudition();
    if (!mounted) return;
    setState(() => _auditionTrackId = track.id);
    VideoPlayerController? ctrl;
    try {
      final uri = await ClipMusicService.resolve(
        track.id,
        previewUrl: track.previewUrl,
      );
      if (!mounted || _auditionTrackId != track.id) return;
      ctrl = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await ctrl.initialize().timeout(const Duration(seconds: 15));
      if (!mounted || _auditionTrackId != track.id) {
        await ctrl.dispose();
        return;
      }
      _auditionPlayer = ctrl;
      await ctrl.setLooping(true);
      await ctrl.play();
      if (mounted) setState(() {});
    } catch (_) {
      await ctrl?.dispose();
      if (mounted && _auditionTrackId == track.id) {
        setState(() => _auditionTrackId = null);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No se pudo reproducir el adelanto de esta canción.'),
        ));
      }
    }
  }

  void _selectTrack(ClipMusicTrack track) {
    _stopAudition();
    setState(() {
      _edit.musicId = track.id;
      _edit.musicTitle = '${track.title} — ${track.author}';
      _edit.musicUrl = track.previewUrl;
      _edit.musicCover = track.artworkUrl;
      _edit.musicOffsetMs = 0;
      _musicDuration = max(track.duration.inMilliseconds, 30000);
      _tool = 'Audio';
    });
  }

  Future<void> _publish() async {
    if (_publishing || _duration == 0) return;
    if (_isEditingText) _commitTextEditor();
    await _stopAudition();
    final length = _edit.endMs - _edit.startMs;
    if (length < 1000 || length > 60000 || length / _edit.speed > 60000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ajusta el clip a un máximo de 60 segundos.')));
      return;
    }
    setState(() {
      _publishing = true;
      _tool = '';
    });
    try {
      await ClipsApi.publish(
        widget.file,
        _edit,
        _caption.text.trim(),
        _requestId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo publicar: $e')));
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  String _time(int ms) =>
      '${(ms ~/ 60000).toString().padLeft(2, '0')}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';

  Widget _volumeSlider(
      String label, IconData icon, double value, ValueChanged<double> onChanged) {
    return Row(
      children: [
        AdaptiveIcon(icon, size: 18, color: Colors.white70),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value.clamp(0.0, 1.0),
              onChanged: _publishing ? null : onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackCover(String? url, {double size = 44}) {
    final clean = url?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFF1A211D),
        child: clean.isNotEmpty
            ? Image.network(
                clean,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: AdaptiveIcon(Icons.music_note_rounded,
                      color: Color(0xFF10D466), size: 20),
                ),
              )
            : const Center(
                child: AdaptiveIcon(Icons.music_note_rounded,
                    color: Color(0xFF10D466), size: 20),
              ),
      ),
    );
  }

  Widget _buildTrimTimeline() {
    final safeDuration = max(_duration, 1);
    final startFrac = (_edit.startMs / safeDuration).clamp(0.0, 1.0);
    final endFrac = (_edit.endMs / safeDuration).clamp(0.0, 1.0);
    final playFrac = (_positionMs / safeDuration).clamp(0.0, 1.0);
    final selectedSec = ((_edit.endMs - _edit.startMs) / 1000 / _edit.speed)
        .clamp(0.0, 60.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              '${_time(_edit.startMs)} — ${_time(_edit.endMs)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${selectedSec.toStringAsFixed(1)} s',
              style: const TextStyle(
                color: Color(0xFF10D466),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => _tool = ''),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF10D466),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Listo',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF171C19),
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Row(
                    children: List.generate(
                      12,
                      (i) => Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          color: i.isEven
                              ? const Color(0xFF202823)
                              : const Color(0xFF1A211D),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: width * startFrac,
                    child: Container(color: Colors.black54),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: width * (1.0 - endFrac),
                    child: Container(color: Colors.black54),
                  ),
                  Positioned(
                    left: width * startFrac,
                    width: max(4.0, width * (endFrac - startFrac)),
                    top: 0,
                    bottom: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: const Color(0xFF10D466), width: 2.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width * playFrac).clamp(0.0, max(0.0, width - 2)),
                    top: 2,
                    bottom: 2,
                    child: Container(
                      width: 2.5,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            activeTrackColor: const Color(0xFF10D466),
            inactiveTrackColor: Colors.white24,
            thumbColor: const Color(0xFF10D466),
          ),
          child: RangeSlider(
            values: RangeValues(
              _edit.startMs.toDouble().clamp(0, _duration.toDouble()),
              _edit.endMs.toDouble().clamp(0, _duration.toDouble()),
            ),
            max: max(1, _duration).toDouble(),
            min: 0,
            onChanged: _publishing
                ? null
                : (range) {
                    final limit =
                        min(60000, (60000 * _edit.speed).floor());
                    var start = range.start.round();
                    var end = range.end.round();
                    if (end - start > limit) {
                      if ((start - _edit.startMs).abs() >
                          (end - _edit.endMs).abs()) {
                        end = min(_duration, start + limit);
                      } else {
                        start = max(0, end - limit);
                      }
                    }
                    if (end - start >= 1000) {
                      setState(() {
                        _edit.startMs = start;
                        _edit.endMs = end;
                      });
                    }
                  },
          ),
        ),
      ],
    );
  }

  Widget _buildInlineTextPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top row: Fonts ("encima fuentes")
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _fontOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final opt = _fontOptions[idx];
              final id = opt['id']!;
              final selected = _draftFont == id;
              return GestureDetector(
                onTap: () => setState(() => _draftFont = id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF10D466)
                        : const Color(0xFF1A201D),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    opt['label']!,
                    style: clipTextStyle(
                      font: id,
                      color: selected ? 0xFF06110A : 0xFFFFFFFF,
                      size: 13,
                    ).copyWith(shadows: const []),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Bottom row: Color circles ("bajo bolitas con los colores")
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _textColors.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final hex = _textColors[idx];
              final selected = _draftColor == hex;
              return GestureDetector(
                onTap: () => setState(() => _draftColor = hex),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Color(hex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF10D466)
                          : Colors.white38,
                      width: selected ? 3 : 1.5,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const AdaptiveIcon(Icons.format_size_rounded,
                size: 18, color: Colors.white70),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 7),
                ),
                child: Slider(
                  min: 14,
                  max: 60,
                  value: _draftSize.clamp(14.0, 60.0),
                  onChanged: (v) => setState(() => _draftSize = v),
                ),
              ),
            ),
            if (_editingText != null)
              TextButton(
                onPressed: () => _commitTextEditor(delete: true),
                style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    visualDensity: VisualDensity.compact),
                child: const Text('Quitar'),
              ),
            FilledButton(
              onPressed: () => _commitTextEditor(),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10D466),
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Listo',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInlineMusicPanel(double maxListHeight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _musicQueryCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchMusic(),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Buscar canción o artista…',
                  hintStyle: const TextStyle(color: Colors.white54),
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xFF171D1A),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    onPressed: _searchMusic,
                    icon: const AdaptiveIcon(Icons.search_rounded,
                        color: Colors.white70, size: 20),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: () {
                _stopAudition();
                setState(() => _tool = '');
              },
              icon: const AdaptiveIcon(Icons.keyboard_arrow_down_rounded,
                  color: Colors.white70),
              tooltip: 'Cerrar música',
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_musicLoading)
          const LinearProgressIndicator(color: Color(0xFF10D466)),
        if (_musicError != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(_musicError!,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
        SizedBox(
          height: maxListHeight,
          child: ListView.separated(
            itemCount: _tracks.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: Color(0xFF1B221E)),
            itemBuilder: (_, i) {
              final track = _tracks[i];
              final isPlayingPreview = _auditionTrackId == track.id;
              final isSelected = _edit.musicId == track.id;
              return InkWell(
                onTap: () => _selectTrack(track),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      _buildTrackCover(track.artworkUrl, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected
                                    ? const Color(0xFF10D466)
                                    : Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _toggleAudition(track),
                        icon: AdaptiveIcon(
                          isPlayingPreview
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_outline_rounded,
                          color: isPlayingPreview
                              ? const Color(0xFF10D466)
                              : Colors.white70,
                          size: 26,
                        ),
                        tooltip: isPlayingPreview
                            ? 'Pausar adelanto'
                            : 'Escuchar adelanto',
                      ),
                      FilledButton(
                        onPressed: () => _selectTrack(track),
                        style: FilledButton.styleFrom(
                          backgroundColor: isSelected
                              ? Colors.white24
                              : const Color(0xFF10D466),
                          foregroundColor:
                              isSelected ? Colors.white : Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          isSelected ? 'Usando' : 'Usar',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAudioPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Text(
              'Audio y volumen',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => _tool = ''),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF10D466),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Listo',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        _volumeSlider(
          'Original',
          Icons.mic_none_rounded,
          _edit.originalVolume,
          (v) => setState(() => _edit.originalVolume = v),
        ),
        if (_edit.musicId != null) ...[
          _volumeSlider(
            'Música',
            Icons.music_note_rounded,
            _edit.musicVolume,
            (v) => setState(() => _edit.musicVolume = v),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF161C19),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildTrackCover(_edit.musicCover, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _edit.musicTitle ?? 'Música seleccionada',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _toggleTool('Música'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF10D466),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Cambiar'),
                ),
                IconButton(
                  onPressed: _publishing
                      ? null
                      : () => setState(() {
                            _edit.musicId = null;
                            _edit.musicTitle = null;
                            _edit.musicUrl = null;
                            _edit.musicCover = null;
                          }),
                  tooltip: 'Quitar música',
                  icon: const AdaptiveIcon(Icons.close_rounded,
                      color: Colors.white70, size: 18),
                ),
              ],
            ),
          ),
          if (_musicDuration > 1000)
            Row(
              children: [
                Text(
                  'Inicio ${_time(_edit.musicOffsetMs)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Expanded(
                  child: Slider(
                    max: max(1, _musicDuration - 1000).toDouble(),
                    value: _edit.musicOffsetMs
                        .toDouble()
                        .clamp(0, max(1, _musicDuration - 1000).toDouble()),
                    onChanged: _publishing
                        ? null
                        : (v) =>
                            setState(() => _edit.musicOffsetMs = v.round()),
                  ),
                ),
              ],
            ),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _toggleTool('Música'),
              icon: const AdaptiveIcon(Icons.music_note_rounded,
                  color: Color(0xFF10D466), size: 18),
              label: const Text(
                'Añadir una canción',
                style: TextStyle(color: Color(0xFF10D466)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFramingPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pellizca y arrastra el vídeo para encuadrarlo',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ),
            Text(
              '${_edit.scale.toStringAsFixed(1)}×',
              style: const TextStyle(
                color: Color(0xFF10D466),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: const Text('Rellenar'),
              selected: _edit.cover,
              onSelected: (_) => setState(() => _edit.cover = true),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Ajustar'),
              selected: !_edit.cover,
              onSelected: (_) => setState(() => _edit.cover = false),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() {
                _edit.scale = 1.0;
                _edit.panX = 0.0;
                _edit.panY = 0.0;
              }),
              child: const Text('Restablecer'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => setState(() => _tool = ''),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10D466),
                foregroundColor: Colors.black,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Listo',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSpeedPanel() {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            children: [.5, 1.0, 1.5, 2.0]
                .map((speed) => ChoiceChip(
                      label: Text('${speed}×'),
                      selected: _edit.speed == speed,
                      onSelected: _publishing
                          ? null
                          : (_) => setState(() {
                                _edit.speed = speed;
                                _edit.endMs = min(
                                  _edit.endMs,
                                  _edit.startMs +
                                      min(60000, (60000 * speed).floor()),
                                );
                              }),
                    ))
                .toList(),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _tool = ''),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF10D466),
            visualDensity: VisualDensity.compact,
          ),
          child: const Text('Listo',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomPadding = media.padding.bottom;
    final musicListHeight = min(230.0, media.size.height * 0.28);

    final tools = <Map<String, dynamic>>[
      {'key': 'Texto', 'icon': Icons.text_fields_rounded},
      {'key': 'Recortar', 'icon': Icons.content_cut_rounded},
      {'key': 'Audio', 'icon': Icons.volume_up_rounded},
      {'key': 'Velocidad', 'icon': Icons.speed_rounded},
      {'key': 'Encuadre', 'icon': Icons.crop_free_rounded},
    ];

    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10D466),
          secondary: Color(0xFF10D466),
          surface: Color(0xFF0C100E),
        ),
      ),
      child: PopScope(
        canPop: !_publishing,
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: true,
          body: Column(
            children: [
              // Top bar respecting top safe area only
              SafeArea(
                bottom: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _publishing
                            ? null
                            : () {
                                _stopAudition();
                                Navigator.pop(context);
                              },
                        icon: const AdaptiveIcon(Icons.close_rounded,
                            color: Colors.white),
                        tooltip: 'Descartar clip',
                      ),
                      Expanded(
                        child: Center(
                          child: InkWell(
                            onPressed: _publishing
                                ? null
                                : () => _toggleTool('Música'),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: _isPickingMusic
                                    ? const Color(0xFF10D466)
                                        .withValues(alpha: 0.2)
                                    : const Color(0xFF151B18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_edit.musicCover != null &&
                                      _edit.musicCover!.isNotEmpty) ...[
                                    _buildTrackCover(_edit.musicCover,
                                        size: 20),
                                    const SizedBox(width: 8),
                                  ] else ...[
                                    const AdaptiveIcon(
                                      Icons.music_note_rounded,
                                      color: Color(0xFF10D466),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      _edit.musicTitle ?? 'Añadir música',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
              ),

              // Shrinking video stage (shrinks smoothly when any tool opens!)
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedPadding(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: _isPanelOpen
                          ? const EdgeInsets.fromLTRB(16, 4, 16, 10)
                          : EdgeInsets.zero,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                            _isPanelOpen ? 18 : 0),
                        child: Container(
                          color: Colors.black,
                          child: ClipPlayer(
                            source: widget.file.path,
                            local: true,
                            edit: _edit,
                            active: !_publishing &&
                                _auditionTrackId == null,
                            forceContain: _isTrimming,
                            enableFramingGestures: _isFraming,
                            hiddenText: _isEditingText ? _editingText : null,
                            onDuration: (duration) {
                              if (mounted) {
                                setState(() {
                                  _duration = duration.inMilliseconds;
                                  _edit.endMs = min(
                                    _duration,
                                    min(60000, (60000 * _edit.speed).floor()),
                                  );
                                });
                              }
                            },
                            onPosition: (pos) {
                              if (_isTrimming && mounted) {
                                final ms = pos.inMilliseconds;
                                if ((ms - _positionMs).abs() >= 120) {
                                  setState(() => _positionMs = ms);
                                }
                              }
                            },
                            onFramingChanged: (scale, panX, panY) {
                              setState(() {
                                _edit.scale = scale;
                                _edit.panX = panX;
                                _edit.panY = panY;
                              });
                            },
                            onTextResized: _publishing
                                ? null
                                : (text, size) => setState(
                                    () => text.size = size.clamp(12.0, 64.0)),
                            onTextTap: _publishing ? null : _openTextEditor,
                            onTextMoved: _publishing
                                ? null
                                : (text, offset) => setState(() {
                                      text.x = offset.dx;
                                      text.y = offset.dy;
                                    }),
                          ),
                        ),
                      ),
                    ),

                    // Inline text typing overlay directly over video (NO popup!)
                    if (_isEditingText)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black45,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: TextField(
                            controller: _textDraftCtrl,
                            focusNode: _textFocus,
                            maxLength: 160,
                            maxLines: 4,
                            minLines: 1,
                            textAlign: TextAlign.center,
                            cursorColor: const Color(0xFF10D466),
                            style: clipTextStyle(
                              font: _draftFont,
                              color: _draftColor,
                              size: _draftSize,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Escribe algo…',
                              hintStyle: TextStyle(color: Colors.white54),
                              counterText: '',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),

                    // Vertical side tools rail (hidden while typing text)
                    if (!_isEditingText)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final item in tools)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Column(
                                    children: [
                                      IconButton.filledTonal(
                                        style: IconButton.styleFrom(
                                          backgroundColor:
                                              _tool == item['key']
                                                  ? const Color(0xFF10D466)
                                                  : Colors.black54,
                                          foregroundColor:
                                              _tool == item['key']
                                                  ? Colors.black
                                                  : Colors.white,
                                        ),
                                        onPressed: _publishing
                                            ? null
                                            : () => _toggleTool(
                                                item['key'] as String),
                                        icon: AdaptiveIcon(
                                            item['icon'] as IconData),
                                        tooltip: item['key'] as String,
                                      ),
                                      Text(
                                        item['key'] as String,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.white,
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

              if (_publishing)
                const LinearProgressIndicator(
                  color: Color(0xFF10D466),
                  semanticsLabel: 'Publicando clip',
                ),

              // Edge-to-edge bottom dock extending all the way to bottom: 0 (no black gap!)
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF0C100E),
                  border: Border(
                    top: BorderSide(color: Color(0xFF1C231F), width: 1),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  bottomPadding + 12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_tool == 'Recortar' && _duration > 0)
                      _buildTrimTimeline()
                    else if (_tool == 'Texto')
                      _buildInlineTextPanel()
                    else if (_tool == 'Música')
                      _buildInlineMusicPanel(musicListHeight)
                    else if (_tool == 'Audio')
                      _buildAudioPanel()
                    else if (_tool == 'Encuadre')
                      _buildFramingPanel()
                    else if (_tool == 'Velocidad')
                      _buildSpeedPanel()
                    else
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _caption,
                              enabled: !_publishing,
                              maxLength: 500,
                              maxLines: 2,
                              minLines: 1,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                hintText: 'Escribe una descripción…',
                                hintStyle: TextStyle(color: Colors.white54),
                                counterText: '',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _publishing || _duration == 0
                                ? null
                                : _publish,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF10D466),
                              foregroundColor: Colors.black,
                            ),
                            child: Text(
                              _publishing ? 'Publicando…' : 'Publicar',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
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
      ),
    );
  }
}
