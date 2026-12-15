import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';

class StickerLibraryPicker extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>> onSelected;
  final String? currentStickerUrl;

  const StickerLibraryPicker({
    super.key,
    required this.onSelected,
    this.currentStickerUrl,
  });

  @override
  State<StickerLibraryPicker> createState() => _StickerLibraryPickerState();
}

class _StickerLibraryPickerState extends State<StickerLibraryPicker> {
  static const _tabNames = [
    'Todos',
    'Populares',
    'Recientes',
    'Favoritos',
    'Mis packs',
    'Para ti',
  ];

  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _stickers = [];
  Map<String, dynamic> _library = {
    'favorites': <String>[],
    'recents': <String>[],
    'collections': <Map<String, dynamic>>[],
  };
  bool _loading = true;
  bool _refreshing = false;
  int _tab = 0;
  String _category = '';
  String? _collectionId;
  String _query = '';
  String? _downloading;

  List<String> get _favorites =>
      List<String>.from(_library['favorites'] as List? ?? const []);
  List<String> get _recents =>
      List<String>.from(_library['recents'] as List? ?? const []);
  List<Map<String, dynamic>> get _collections =>
      (_library['collections'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _id(Map<String, dynamic> sticker) =>
      (sticker['id'] ?? sticker['url'] ?? '').toString();

  String _name(Map<String, dynamic> sticker) {
    final name = (sticker['name'] ?? '').toString().trim();
    return name.isEmpty ? 'Sticker' : name;
  }

  Map<String, dynamic>? _collectionById(String? id) {
    for (final collection in _collections) {
      if (collection['id']?.toString() == id) return collection;
    }
    return null;
  }

  List<String> _tags(Map<String, dynamic> sticker) {
    final raw = sticker['tags'];
    if (raw is List) {
      return raw
          .map((tag) => tag.toString().trim())
          .where((tag) => tag.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .replaceAll(RegExp(r'^[\[\{]|[\]\}]$'), '')
          .split(RegExp(r'[,;]'))
          .map((tag) => tag.replaceAll('"', '').trim())
          .where((tag) => tag.isNotEmpty)
          .toList();
    }
    return const [];
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    final results = await Future.wait<dynamic>([
      ApiService.getApprovedStickers(forceRefresh: refresh),
      ApiService.getStickerLibrary(forceRefresh: refresh),
    ]);
    if (!mounted) return;
    setState(() {
      _stickers = (results[0] as List<Map<String, dynamic>>?) ?? [];
      _library = Map<String, dynamic>.from(results[1] as Map? ?? const {});
      _library['favorites'] ??= <String>[];
      _library['recents'] ??= <String>[];
      _library['collections'] ??= <Map<String, dynamic>>[];
      _loading = false;
      _refreshing = false;
    });
  }

  Future<void> _saveLibrary() async {
    final saved = await ApiService.saveStickerLibrary(_library);
    if (!mounted) return;
    setState(() => _library = saved);
  }

  Future<void> _select(Map<String, dynamic> sticker) async {
    final id = _id(sticker);
    final recents = _recents..remove(id);
    if (id.isNotEmpty) recents.insert(0, id);
    _library['recents'] = recents.take(50).toList();
    unawaited(_saveLibrary());
    unawaited(ApiService.recordStickerUse(id));
    widget.onSelected(sticker);
  }

  Future<void> _toggleFavorite(Map<String, dynamic> sticker) async {
    final id = _id(sticker);
    if (id.isEmpty) return;
    final favorites = _favorites;
    if (favorites.contains(id)) {
      favorites.remove(id);
    } else {
      favorites.insert(0, id);
    }
    setState(() => _library['favorites'] = favorites.take(300).toList());
    await _saveLibrary();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(favorites.contains(id)
            ? 'Añadido a favoritos'
            : 'Quitado de favoritos'),
        duration: const Duration(seconds: 1),
      ));
    }
  }

  Future<void> _createCollection({String? initialStickerId}) async {
    if (_collections.length >= 30) {
      _message('Has llegado al límite de 30 packs.');
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Crear un pack'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nombre del pack'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Crear')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final collections = _collections;
    final duplicate = collections.any((item) =>
        (item['name'] ?? '').toString().toLowerCase() ==
        name.trim().toLowerCase());
    if (duplicate) {
      _message('Ya tienes un pack con ese nombre.');
      return;
    }
    collections.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': name.trim(),
      'stickerIds':
          initialStickerId == null ? <String>[] : <String>[initialStickerId],
    });
    setState(() {
      _library['collections'] = collections;
      _tab = 4;
      _collectionId = collections.first['id']?.toString();
    });
    await _saveLibrary();
  }

  Future<void> _addToCollection(Map<String, dynamic> sticker) async {
    final id = _id(sticker);
    if (id.isEmpty) return;
    if (_collections.isEmpty) {
      await _createCollection(initialStickerId: id);
      return;
    }
    final collections = _collections;
    final selected = <String>{};
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Añadir a un pack'),
          content: SizedBox(
            width: 360,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final collection in collections)
                  CheckboxListTile(
                    value: selected.contains(collection['id']),
                    title: Text(collection['name']?.toString() ?? 'Pack'),
                    onChanged: (checked) => setDialogState(() {
                      if (checked == true) {
                        selected.add(collection['id'].toString());
                      } else {
                        selected.remove(collection['id'].toString());
                      }
                    }),
                  ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _createCollection(initialStickerId: id);
                  },
                  icon: const AdaptiveIcon(Icons.add_rounded),
                  label: const Text('Crear otro pack'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (selected.isEmpty) return;
    for (final collection in collections) {
      if (!selected.contains(collection['id'])) continue;
      final ids =
          List<String>.from(collection['stickerIds'] as List? ?? const []);
      if (!ids.contains(id) && ids.length < 40) ids.add(id);
      collection['stickerIds'] = ids;
    }
    setState(() => _library['collections'] = collections);
    await _saveLibrary();
    if (mounted) _message('Sticker añadido al pack.');
  }

  Future<void> _removeCollection(Map<String, dynamic> collection) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar pack'),
        content: Text(
            '¿Eliminar «${collection['name']}»? Los stickers no se borrarán.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirmed != true) return;
    final collections = _collections
      ..removeWhere((item) => item['id'] == collection['id']);
    setState(() {
      _library['collections'] = collections;
      _collectionId = null;
    });
    await _saveLibrary();
  }

  Future<void> _downloadPack(Map<String, dynamic> collection) async {
    final ids =
        List<String>.from(collection['stickerIds'] as List? ?? const []);
    final stickers =
        _stickers.where((sticker) => ids.contains(_id(sticker))).toList();
    var downloaded = 0;
    setState(() => _downloading = collection['id']?.toString());
    for (final sticker in stickers) {
      final url = sticker['url']?.toString() ?? '';
      if (url.isEmpty) continue;
      try {
        await DefaultCacheManager().downloadFile(url);
        downloaded++;
      } catch (_) {}
      if (!mounted) return;
    }
    setState(() => _downloading = null);
    if (mounted) {
      _message(
          'Listos $downloaded de ${stickers.length} stickers sin conexión.');
    }
  }

  Future<void> _showDetails(Map<String, dynamic> sticker) async {
    final colors = AppColors.of(context);
    final id = _id(sticker);
    final url = sticker['url']?.toString() ?? '';
    final profile = sticker['profiles'] is Map
        ? Map<String, dynamic>.from(sticker['profiles'] as Map)
        : <String, dynamic>{};
    final author = (sticker['author_username'] ??
            profile['username'] ??
            sticker['username'] ??
            'Creador de Kirux')
        .toString();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.cardElevated,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                  child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: colors.border,
                          borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 18),
              SizedBox(
                height: 190,
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  placeholder: (_, __) =>
                      const Center(child: CircularProgressIndicator()),
                  errorWidget: (_, __, ___) =>
                      const AdaptiveIcon(Icons.broken_image_outlined, size: 48),
                ),
              ),
              const SizedBox(height: 14),
              Text(_name(sticker),
                  style: TextStyle(
                      color: colors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Creado por @$author',
                  style: TextStyle(color: colors.subtext)),
              if (_tags(sticker).isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: _tags(sticker)
                        .map((tag) => Chip(
                            label: Text('#$tag'),
                            visualDensity: VisualDensity.compact))
                        .toList()),
              ],
              const SizedBox(height: 8),
              Text(
                  '${sticker['usage_count'] ?? 0} usos · ${(sticker['type'] ?? 'imagen').toString()}',
                  style: TextStyle(color: colors.subtext, fontSize: 12)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      await _toggleFavorite(sticker);
                    },
                    icon: AdaptiveIcon(_favorites.contains(id)
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded),
                    label: Text(
                        _favorites.contains(id) ? 'Favorito' : 'Favoritos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _addToCollection(sticker);
                    },
                    icon: const AdaptiveIcon(Icons.folder_copy_outlined),
                    label: const Text('Añadir a pack'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await DefaultCacheManager().downloadFile(url);
                        if (mounted) {
                          _message(
                              'Sticker guardado para usarlo sin conexión.');
                        }
                      } catch (_) {
                        if (mounted) _message('No se pudo guardar el sticker.');
                      }
                    },
                    icon: const AdaptiveIcon(Icons.download_rounded),
                    label: const Text('Sin conexión'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _report(sticker);
                    },
                    icon: const AdaptiveIcon(Icons.flag_outlined),
                    label: const Text('Reportar'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _select(sticker);
                },
                icon: const AdaptiveIcon(Icons.send_rounded),
                label: const Text('Usar sticker'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _report(Map<String, dynamic> sticker) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('¿Por qué reportas este sticker?'),
        children: [
          for (final option in [
            'Contenido inapropiado',
            'Acoso o discurso de odio',
            'Suplantación o derechos de autor',
            'Spam'
          ])
            SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, option),
                child: Text(option)),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await ApiService.reportSticker(_id(sticker), reason);
      if (mounted) _message('Reporte enviado al equipo de moderación.');
    } catch (error) {
      if (mounted) _message(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  List<String> get _availableCategories => _stickers
      .expand(_tags)
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  List<Map<String, dynamic>> get _visibleStickers {
    Iterable<Map<String, dynamic>> items = _stickers;
    if (_tab == 1) {
      items = items.toList()
        ..sort((a, b) => _useCount(b).compareTo(_useCount(a)));
    } else if (_tab == 2) {
      final recentIds = _recents;
      final order = <String, int>{
        for (var index = 0; index < recentIds.length; index++)
          recentIds[index]: index,
      };
      items = items.where((sticker) => order.containsKey(_id(sticker))).toList()
        ..sort(
            (a, b) => (order[_id(a)] ?? 999).compareTo(order[_id(b)] ?? 999));
    } else if (_tab == 3) {
      items = items.where((sticker) => _favorites.contains(_id(sticker)));
    } else if (_tab == 4) {
      final selected = _collectionById(_collectionId);
      if (selected == null) return const [];
      final ids =
          List<String>.from(selected['stickerIds'] as List? ?? const []);
      items = items.where((sticker) => ids.contains(_id(sticker)));
    } else if (_tab == 5) {
      final favoriteTags = _tagsForIds(_favorites);
      final recentTags = _tagsForIds(_recents);
      items = items
          .where((sticker) => !_favorites.contains(_id(sticker)))
          .toList()
        ..sort((a, b) => _recommendationScore(b, favoriteTags, recentTags)
            .compareTo(_recommendationScore(a, favoriteTags, recentTags)));
    }
    if (_category.isNotEmpty) {
      items = items.where((sticker) => _tags(sticker)
          .any((tag) => tag.toLowerCase() == _category.toLowerCase()));
    }
    if (_query.trim().isNotEmpty) {
      final query =
          _query.trim().toLowerCase().replaceFirst(RegExp(r'^[@#]'), '');
      items = items.where((sticker) {
        final author = (sticker['author_username'] ?? sticker['username'] ?? '')
            .toString();
        return _name(sticker).toLowerCase().contains(query) ||
            author.toLowerCase().contains(query) ||
            _tags(sticker).any((tag) => tag.toLowerCase().contains(query));
      });
    }
    return items.toList();
  }

  int _useCount(Map<String, dynamic> sticker) =>
      int.tryParse(sticker['usage_count']?.toString() ?? '') ?? 0;

  Set<String> _tagsForIds(List<String> ids) => _stickers
      .where((sticker) => ids.contains(_id(sticker)))
      .expand(_tags)
      .map((tag) => tag.toLowerCase())
      .toSet();

  int _recommendationScore(
    Map<String, dynamic> sticker,
    Set<String> favoriteTags,
    Set<String> recentTags,
  ) {
    final tags = _tags(sticker).map((tag) => tag.toLowerCase()).toSet();
    final favoriteMatches = tags.intersection(favoriteTags).length;
    final recentMatches = tags.intersection(recentTags).length;
    final usage = _useCount(sticker).clamp(0, 100);
    return favoriteMatches * 30 + recentMatches * 18 + usage;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());

    final collections = _collections;
    final visible = _visibleStickers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar sticker, tag o creador…',
                  prefixIcon: const AdaptiveIcon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: () => setState(() {
                            _searchController.clear();
                            _query = '';
                          }),
                          icon: const AdaptiveIcon(Icons.close_rounded),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: colors.inputBg,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Actualizar stickers',
              onPressed: _refreshing ? null : () => _load(refresh: true),
              icon: _refreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const AdaptiveIcon(Icons.refresh_rounded),
            ),
            if (_tab == 4)
              IconButton(
                tooltip: 'Crear pack',
                onPressed: _createCollection,
                icon: const AdaptiveIcon(Icons.create_new_folder_outlined),
              ),
          ],
        ),
        const SizedBox(height: 7),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _tabNames.length,
            separatorBuilder: (_, __) => const SizedBox(width: 7),
            itemBuilder: (context, index) => ChoiceChip(
              label: Text(_tabNames[index]),
              selected: _tab == index,
              onSelected: (_) => setState(() {
                _tab = index;
                _category = '';
                _collectionId = null;
              }),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        if (_tab == 0 && _availableCategories.isNotEmpty) ...[
          const SizedBox(height: 5),
          SizedBox(
            height: 31,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _categoryChip('Todos los temas', ''),
                for (final category in _availableCategories.take(24))
                  _categoryChip('#$category', category),
              ],
            ),
          ),
        ],
        if (_tab == 4 && collections.isNotEmpty && _collectionId == null)
          Expanded(child: _buildCollectionList(collections, colors)),
        if (_tab == 4 && _collectionId != null)
          _buildSelectedCollectionHeader(collections, colors),
        if (!(_tab == 4 && collections.isNotEmpty && _collectionId == null))
          Expanded(
            child: visible.isEmpty
                ? _emptyState(colors, collections.isEmpty && _tab == 4)
                : GridView.builder(
                    padding: const EdgeInsets.only(top: 8, bottom: 6),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:
                          MediaQuery.of(context).size.width < 380 ? 4 : 5,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1,
                    ),
                    itemCount: visible.length,
                    itemBuilder: (context, index) =>
                        _stickerTile(visible[index], colors),
                  ),
          ),
      ],
    );
  }

  Widget _categoryChip(String label, String category) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 11)),
          selected: _category == category,
          onSelected: (_) => setState(() => _category = category),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );

  Widget _emptyState(AppColors colors, bool canCreatePack) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(
                canCreatePack
                    ? Icons.folder_open_rounded
                    : Icons.sentiment_dissatisfied_rounded,
                size: 34,
                color: colors.subtext),
            const SizedBox(height: 8),
            Text(
              canCreatePack
                  ? 'Aún no tienes packs'
                  : 'No hay stickers con ese filtro',
              style:
                  TextStyle(color: colors.subtext, fontWeight: FontWeight.w600),
            ),
            if (canCreatePack) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: _createCollection,
                  icon: const AdaptiveIcon(Icons.add_rounded),
                  label: const Text('Crear mi primer pack')),
            ],
          ],
        ),
      );

  Widget _stickerTile(Map<String, dynamic> sticker, AppColors colors) {
    final id = _id(sticker);
    final url = sticker['url']?.toString() ?? '';
    final selected = widget.currentStickerUrl == url;
    final favorite = _favorites.contains(id);
    return Semantics(
      button: true,
      label:
          '${_name(sticker)}${favorite ? ', favorito' : ''}. Mantén pulsado para ver detalles.',
      child: GestureDetector(
        onTap: () => _select(sticker),
        onLongPress: () => _showDetails(sticker),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: colors.inputBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
                color: selected
                    ? colors.primary
                    : colors.border.withValues(alpha: .55),
                width: selected ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  memCacheWidth: 180,
                  placeholder: (_, __) => Center(
                      child: SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 1.8, color: colors.primary))),
                  errorWidget: (_, __, ___) =>
                      AdaptiveIcon(Icons.broken_image_outlined, color: colors.subtext),
                ),
              ),
              Positioned(
                top: 1,
                right: 1,
                child: Material(
                  color: Colors.black.withValues(alpha: .5),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip:
                        favorite ? 'Quitar de favoritos' : 'Añadir a favoritos',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(3),
                    constraints:
                        const BoxConstraints(minWidth: 30, minHeight: 30),
                    onPressed: () => _toggleFavorite(sticker),
                    icon: AdaptiveIcon(
                        favorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 16,
                        color: favorite ? Colors.pinkAccent : Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionList(
          List<Map<String, dynamic>> collections, AppColors colors) =>
      ListView.separated(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        itemCount: collections.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final collection = collections[index];
          final ids =
              List<String>.from(collection['stickerIds'] as List? ?? const []);
          final covers = _stickers
              .where((sticker) => ids.contains(_id(sticker)))
              .take(3)
              .toList();
          return Card(
            color: colors.inputBg,
            child: ListTile(
              onTap: () =>
                  setState(() => _collectionId = collection['id']?.toString()),
              leading: SizedBox(
                width: 48,
                child: Stack(children: [
                  for (var i = 0; i < covers.length; i++)
                    Positioned(
                        left: i * 12,
                        child: CircleAvatar(
                            radius: 17,
                            backgroundColor: colors.cardElevated,
                            child: ClipOval(
                                child: CachedNetworkImage(
                                    imageUrl:
                                        covers[i]['url']?.toString() ?? '',
                                    width: 30,
                                    height: 30,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => const AdaptiveIcon(
                                        Icons.sticky_note_2_outlined,
                                        size: 15))))),
                ]),
              ),
              title: Text(collection['name']?.toString() ?? 'Pack',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${ids.length} stickers · mantén pulsado para eliminar',
                  style: TextStyle(color: colors.subtext, fontSize: 11)),
              trailing: _downloading == collection['id']
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      tooltip: 'Descargar pack',
                      onPressed: () => _downloadPack(collection),
                      icon: const AdaptiveIcon(Icons.download_for_offline_outlined)),
              onLongPress: () => _removeCollection(collection),
            ),
          );
        },
      );

  Widget _buildSelectedCollectionHeader(
      List<Map<String, dynamic>> collections, AppColors colors) {
    final selected = _collectionById(_collectionId);
    if (selected == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(children: [
        IconButton(
            tooltip: 'Volver a mis packs',
            onPressed: () => setState(() => _collectionId = null),
            icon: const AdaptiveIcon(Icons.arrow_back_rounded)),
        Expanded(
            child: Text(selected['name']?.toString() ?? 'Pack',
                style:
                    TextStyle(color: colors.text, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis)),
        TextButton.icon(
            onPressed: () => _downloadPack(selected),
            icon: const AdaptiveIcon(Icons.download_for_offline_outlined, size: 18),
            label: const Text('Descargar')),
      ]),
    );
  }
}
