import 'dart:math';
import 'package:flutter/material.dart';
import '../../widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/post/clip_model.dart';
import '../../services/api/clips_api.dart';
import '../../services/media/clip_music_service.dart';
import '../../widgets/media/clip_player.dart';

Future<bool?> openClipEditor(BuildContext context) async {
  try {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null || !context.mounted) return false;
    if (await file.length() > 300 * 1024 * 1024)
      throw Exception('El vídeo debe ocupar menos de 300 MB.');
    if (!context.mounted) return false;
    return Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => ClipEditorScreen(file: file), fullscreenDialog: true));
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir el vídeo: $e')));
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
  final _edit = ClipEdit();
  final _caption = TextEditingController();
  final _requestId =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}';
  int _duration = 0;
  bool _publishing = false, _previewActive = true;
  String _tool = '';

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _text([ClipText? existing]) async {
    if (existing == null && _edit.texts.length >= 8) return;
    final controller = TextEditingController(text: existing?.text ?? '');
    var color = existing?.color ?? 0xFFFFFFFF;
    var size = existing?.size ?? 28.0;
    final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(existing == null ? 'Añadir texto' : 'Editar texto'),
              content: StatefulBuilder(
                  builder: (context, update) => SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        TextField(
                            controller: controller,
                            autofocus: true,
                            maxLength: 160,
                            maxLines: 3,
                            decoration: const InputDecoration(
                                labelText: 'Texto del clip')),
                        Row(children: [
                          const Text('Tamaño'),
                          Expanded(
                              child: Slider(
                                  min: 12,
                                  max: 64,
                                  value: size,
                                  onChanged: (v) => update(() => size = v)))
                        ]),
                        Wrap(
                            spacing: 8,
                            children: [
                              0xFFFFFFFF,
                              0xFF10D466,
                              0xFFFFD54F,
                              0xFFFF5252,
                              0xFF80D8FF
                            ]
                                .map((value) => IconButton(
                                    onPressed: () =>
                                        update(() => color = value),
                                    tooltip: 'Color de texto',
                                    icon: AdaptiveIcon(
                                        color == value
                                            ? Icons.check_circle
                                            : Icons.circle,
                                        color: Color(value))))
                                .toList()),
                      ]))),
              actions: [
                if (existing != null)
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, ''),
                      child: const Text('Eliminar')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                    child: const Text('Guardar'))
              ],
            ));
    controller.dispose();
    if (result == null || !mounted) return;
    setState(() {
      if (existing != null) {
        if (result.isEmpty) {
          _edit.texts.remove(existing);
        } else {
          existing.text = result;
          existing.color = color;
          existing.size = size;
        }
      } else if (result.isNotEmpty) {
        _edit.texts.add(ClipText(text: result, color: color, size: size));
      }
    });
  }

  Future<void> _music() async {
    setState(() => _previewActive = false);
    final track = await showModalBottomSheet<ClipMusicTrack>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _MusicPicker());
    if (!mounted) return;
    setState(() {
      _previewActive = true;
      if (track != null) {
        _edit.musicId = track.id;
        _edit.musicTitle = '${track.title} — ${track.author}';
        _edit.musicOffsetMs = 0;
        _musicDuration = track.duration.inMilliseconds;
        _tool = 'Audio';
      }
    });
  }

  int _musicDuration = 0;

  Future<void> _publish() async {
    if (_publishing || _duration == 0) return;
    final length = _edit.endMs - _edit.startMs;
    if (length < 1000 || length > 60000 || length / _edit.speed > 60000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ajusta el clip a un máximo de 60 segundos.')));
      return;
    }
    setState(() {
      _publishing = true;
      _previewActive = false;
    });
    try {
      await ClipsApi.publish(
          widget.file, _edit, _caption.text.trim(), _requestId);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo publicar: $e')));
    } finally {
      if (mounted)
        setState(() {
          _publishing = false;
          _previewActive = true;
        });
    }
  }

  String _time(int ms) =>
      '${(ms ~/ 60000).toString().padLeft(2, '0')}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';

  Widget _slider(String label, double value, ValueChanged<double> onChanged) =>
      Row(children: [
        SizedBox(width: 100, child: Text(label)),
        Expanded(
            child:
                Slider(value: value, onChanged: _publishing ? null : onChanged))
      ]);

  @override
  Widget build(BuildContext context) => Theme(
      data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
              primary: Color(0xFF10D466),
              secondary: Color(0xFF10D466),
              surface: Color(0xFF101411))),
      child: PopScope(
        canPop: !_publishing,
        child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(fit: StackFit.expand, children: [
              ClipPlayer(
                source: widget.file.path,
                local: true,
                edit: _edit,
                active: _previewActive,
                onDuration: (duration) {
                  if (mounted)
                    setState(() {
                      _duration = duration.inMilliseconds;
                      _edit.endMs = min(
                          _duration, min(60000, (60000 * _edit.speed).floor()));
                    });
                },
                onTextResized: _publishing
                    ? null
                    : (text, size) =>
                        setState(() => text.size = size.clamp(12.0, 64.0)),
                onTextTap: _publishing ? null : _text,
                onTextMoved: _publishing
                    ? null
                    : (text, offset) => setState(() {
                          text.x = offset.dx;
                          text.y = offset.dy;
                        }),
              ),
              SafeArea(
                  child: Column(children: [
                Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(children: [
                      IconButton(
                          onPressed:
                              _publishing ? null : () => Navigator.pop(context),
                          icon: const AdaptiveIcon(Icons.close),
                          tooltip: 'Descartar clip'),
                      Expanded(
                          child: TextButton.icon(
                              onPressed: _publishing ? null : _music,
                              icon: const AdaptiveIcon(Icons.music_note,
                                  color: Colors.white),
                              label: Text(
                                  _edit.musicTitle ?? 'Añade una canción',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      const TextStyle(color: Colors.white)))),
                      const SizedBox(width: 40)
                    ])),
                Expanded(
                    child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final entry in <String, IconData>{
                                    'Texto': Icons.text_fields,
                                    'Recortar': Icons.content_cut,
                                    'Audio': Icons.volume_up,
                                    'Velocidad': Icons.speed,
                                    'Encuadre': Icons.crop
                                  }.entries)
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 4),
                                        child: Column(children: [
                                          IconButton.filledTonal(
                                              style: IconButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.black54,
                                                  foregroundColor:
                                                      Colors.white),
                                              onPressed: _publishing
                                                  ? null
                                                  : () {
                                                      if (entry.key ==
                                                          'Texto') {
                                                        _text();
                                                      } else if (entry.key ==
                                                          'Encuadre') {
                                                        setState(() =>
                                                            _edit.cover =
                                                                !_edit.cover);
                                                      } else {
                                                        setState(() => _tool =
                                                            _tool == entry.key
                                                                ? ''
                                                                : entry.key);
                                                      }
                                                    },
                                              icon: AdaptiveIcon(entry.value),
                                              tooltip: entry.key),
                                          Text(entry.key,
                                              style: const TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.white))
                                        ])),
                                ])))),
                if (_publishing)
                  const LinearProgressIndicator(
                      semanticsLabel: 'Publicando clip'),
                Container(
                    color: Colors.black87,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: SingleChildScrollView(
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Column(children: [
                                  if (_tool == 'Recortar' && _duration > 0) ...[
                                    Text(
                                        '${_time(_edit.startMs)} — ${_time(_edit.endMs)} · ${((_edit.endMs - _edit.startMs) / 1000 / _edit.speed).toStringAsFixed(1)} s',
                                        style: const TextStyle(
                                            color: Colors.white70)),
                                    RangeSlider(
                                        values: RangeValues(
                                            _edit.startMs.toDouble(),
                                            _edit.endMs.toDouble()),
                                        max: _duration.toDouble(),
                                        min: 0,
                                        onChanged: _publishing
                                            ? null
                                            : (range) {
                                                final limit = min(
                                                    60000,
                                                    (60000 * _edit.speed)
                                                        .floor());
                                                var start = range.start.round(),
                                                    end = range.end.round();
                                                if (end - start > limit) {
                                                  if ((start - _edit.startMs)
                                                          .abs() >
                                                      (end - _edit.endMs)
                                                          .abs()) {
                                                    end = min(_duration,
                                                        start + limit);
                                                  } else {
                                                    start = max(0, end - limit);
                                                  }
                                                }
                                                if (end - start >= 1000)
                                                  setState(() {
                                                    _edit.startMs = start;
                                                    _edit.endMs = end;
                                                  });
                                              }),
                                  ],
                                  if (_tool == 'Velocidad')
                                    Wrap(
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
                                                                  min(
                                                                      60000,
                                                                      (60000 *
                                                                              speed)
                                                                          .floor()));
                                                        })))
                                            .toList()),
                                  if (_tool == 'Audio') ...[
                                    _slider(
                                        'Original',
                                        _edit.originalVolume,
                                        (v) => setState(
                                            () => _edit.originalVolume = v)),
                                    if (_edit.musicId != null) ...[
                                      _slider(
                                          'Música',
                                          _edit.musicVolume,
                                          (v) => setState(
                                              () => _edit.musicVolume = v)),
                                      Row(children: [
                                        Expanded(
                                            child: Text(
                                                _edit.musicTitle ?? 'Música',
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis)),
                                        IconButton(
                                            onPressed: _publishing
                                                ? null
                                                : () => setState(() {
                                                      _edit.musicId = null;
                                                      _edit.musicTitle = null;
                                                    }),
                                            tooltip: 'Quitar música',
                                            icon:
                                                const AdaptiveIcon(Icons.close))
                                      ]),
                                      if (_musicDuration > 0)
                                        Row(children: [
                                          Text(
                                              'Desde ${_time(_edit.musicOffsetMs)}'),
                                          Expanded(
                                              child: Slider(
                                                  max: max(1,
                                                          _musicDuration - 1000)
                                                      .toDouble(),
                                                  value: _edit.musicOffsetMs
                                                      .toDouble(),
                                                  onChanged: _publishing
                                                      ? null
                                                      : (v) => setState(() =>
                                                          _edit.musicOffsetMs =
                                                              v.round())))
                                        ]),
                                    ],
                                  ],
                                  Row(children: [
                                    Expanded(
                                        child: TextField(
                                            controller: _caption,
                                            enabled: !_publishing,
                                            maxLength: 500,
                                            maxLines: 2,
                                            minLines: 1,
                                            decoration: const InputDecoration(
                                                hintText:
                                                    'Escribe una descripción…',
                                                counterText: '',
                                                border: InputBorder.none))),
                                    const SizedBox(width: 8),
                                    FilledButton(
                                        onPressed: _publishing || _duration == 0
                                            ? null
                                            : _publish,
                                        child: Text(_publishing
                                            ? 'Publicando…'
                                            : 'Publicar'))
                                  ]),
                                ])))))
              ])),
            ])),
      ));
}

class _MusicPicker extends StatefulWidget {
  const _MusicPicker();
  @override
  State<_MusicPicker> createState() => _MusicPickerState();
}

class _MusicPickerState extends State<_MusicPicker> {
  final _query = TextEditingController();
  List<ClipMusicTrack> _tracks = [];
  bool _loading = false;
  String? _error;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _generation++;
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tracks = _query.text.trim().isEmpty
          ? await ClipMusicService.recommended()
          : await ClipMusicService.search(_query.text.trim());
      if (mounted && generation == _generation)
        setState(() {
          _tracks = tracks;
          if (tracks.isEmpty) _error = 'No se encontraron canciones.';
        });
    } catch (_) {
      if (mounted && generation == _generation)
        setState(() =>
            _error = 'No se pudo buscar en YouTube. Vuelve a intentarlo.');
    } finally {
      if (mounted && generation == _generation)
        setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * .8,
      child: Padding(
          padding: EdgeInsets.fromLTRB(
              20, 16, 20, MediaQuery.viewInsetsOf(context).bottom),
          child: Column(children: [
            Row(children: [
              const Expanded(
                  child: Text('Añade una canción',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700))),
              IconButton(
                  onPressed: _loading ? null : _search,
                  icon: const AdaptiveIcon(Icons.refresh),
                  tooltip: 'Actualizar canciones'),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const AdaptiveIcon(Icons.close),
                  tooltip: 'Cerrar búsqueda')
            ]),
            TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                    labelText: 'Canción o artista',
                    suffixIcon: IconButton(
                        onPressed: _search,
                        icon: const AdaptiveIcon(Icons.search),
                        tooltip: 'Buscar'))),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
            Expanded(
                child: ListView.builder(
                    itemCount: _tracks.length,
                    itemBuilder: (_, i) {
                      final track = _tracks[i];
                      return ListTile(
                          leading: const AdaptiveIcon(Icons.music_note),
                          title: Text(track.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(track.author),
                          trailing: const AdaptiveIcon(Icons.add),
                          onTap: () => Navigator.pop(context, track));
                    })),
          ])));
}
