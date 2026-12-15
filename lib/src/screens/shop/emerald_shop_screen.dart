import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../services/api/emeralds_api.dart';
import '../../theme/app_theme.dart';
import 'kirux_news_screen.dart';

class EmeraldShopScreen extends StatefulWidget {
  const EmeraldShopScreen({super.key});

  @override
  State<EmeraldShopScreen> createState() => _EmeraldShopScreenState();
}

class _EmeraldShopScreenState extends State<EmeraldShopScreen> {
  static const _categories = <String, String>{
    'all': 'Todo',
    'frame': 'Marcos',
    'theme': 'Diseños',
    'effect': 'Efectos',
    'sticker': 'Pegatinas',
    'font': 'Fuentes',
    'subscription': 'Suscripción',
  };

  List<Map<String, dynamic>> _catalog = const [];
  List<Map<String, dynamic>> _inventory = const [];
  Map<String, dynamic> _equipped = <String, dynamic>{};
  Map<String, dynamic> _draft = <String, dynamic>{};
  int _balance = 0;
  int _tab = 0;
  String _category = 'all';
  String _searchQuery = '';
  String? _busyItem;
  bool _saving = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<Map<String, dynamic>> _maps(dynamic value) => value is List
      ? value.map(_map).toList(growable: true)
      : <Map<String, dynamic>>[];

  Map<String, dynamic> _draftFrom(Map<String, dynamic> equipped) => {
        'frameId': _map(equipped['frame'])['id'],
        'themeId': _map(equipped['theme'])['id'],
        'effectId': _map(equipped['effect'])['id'],
        'fontId': _map(equipped['font'])['id'],
        'stickers': _maps(equipped['stickers'])
            .map((item) => <String, dynamic>{
                  'itemId': item['itemId'],
                  'x': item['x'],
                  'y': item['y'],
                  'rotation': item['rotation'],
                })
            .toList(),
      };

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final values = await Future.wait([
        EmeraldsApi.getCatalog(),
        EmeraldsApi.getMine(),
      ]);
      final mine = _map(values[1]);
      final equipped = _map(mine['equipped']);
      if (!mounted) return;
      setState(() {
        _catalog = _maps(values[0]);
        _inventory = _maps(mine['inventory']);
        _balance = (mine['balance'] as num?)?.toInt() ?? 0;
        _equipped = equipped;
        _draft = _draftFrom(equipped);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Set<String> get _ownedIds =>
      _inventory.map((item) => item['id'].toString()).toSet();

  Future<void> _buy(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    if (id == null || id.isEmpty || _busyItem != null) return;
    setState(() => _busyItem = id);
    try {
      final result = await EmeraldsApi.purchase(id);
      if (!mounted) return;
      setState(
          () => _balance = (result['balance'] as num?)?.toInt() ?? _balance);
      await _load(showLoading: false);
      if (mounted) _message('¡Listo! Ya tienes ${item['name']}.');
    } catch (error) {
      if (mounted) _message(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busyItem = null);
    }
  }

  Future<void> _save({bool showMessage = true}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final result = await EmeraldsApi.saveProfile(_draft);
      if (!mounted) return;
      final equipped = _map(result['equipped']);
      setState(() {
        _equipped = equipped;
        _draft = _draftFrom(equipped);
      });
      if (showMessage) _message('Tu perfil ya está actualizado.');
    } catch (error) {
      if (mounted) _message(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
  }

  void _selectEquipment(Map<String, dynamic> item) {
    final category = item['category']?.toString();
    final id = item['id']?.toString();
    final slot = const <String, String>{
      'frame': 'frameId',
      'theme': 'themeId',
      'effect': 'effectId',
      'font': 'fontId',
    }[category];
    if (slot == null || id == null) return;
    setState(() => _draft[slot] = _draft[slot] == id ? null : id);
  }

  void _toggleSticker(Map<String, dynamic> item) {
    final id = item['id']?.toString();
    if (id == null) return;
    final stickers = _maps(_draft['stickers']);
    final existing = stickers.indexWhere((sticker) => sticker['itemId'] == id);
    if (existing >= 0) {
      stickers.removeAt(existing);
    } else {
      if (stickers.length >= 8) {
        _message('Puedes colocar hasta 8 pegatinas.');
        return;
      }
      final positions = const [0.22, 0.78, 0.5, 0.34, 0.66, 0.17, 0.83, 0.5];
      stickers.add({
        'itemId': id,
        'x': positions[stickers.length],
        'y': stickers.length.isEven ? 0.22 : 0.7,
        'rotation': 0,
      });
    }
    setState(() => _draft['stickers'] = stickers);
  }

  void _moveSticker(String id, Offset delta, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final stickers = _maps(_draft['stickers']);
    final index = stickers.indexWhere((sticker) => sticker['itemId'] == id);
    if (index < 0) return;
    final sticker = Map<String, dynamic>.from(stickers[index]);
    sticker['x'] =
        (((sticker['x'] as num?)?.toDouble() ?? 0.5) + delta.dx / size.width)
            .clamp(0.05, 0.95);
    sticker['y'] =
        (((sticker['y'] as num?)?.toDouble() ?? 0.5) + delta.dy / size.height)
            .clamp(0.05, 0.95);
    stickers[index] = sticker;
    setState(() => _draft['stickers'] = stickers);
  }

  Color _hexColor(dynamic value, Color fallback) {
    final text = value?.toString() ?? '';
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(text)) return fallback;
    return Color(int.parse(text.substring(1), radix: 16) | 0xFF000000);
  }

  void _showAdRewardStatus() => _message(
        'Las recompensas por anuncios están desactivadas hasta que el backend '
        'valide la notificación firmada del proveedor.',
      );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        toolbarHeight: 64,
        centerTitle: false,
        title: Text(
          'Tienda Kirux',
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: -0.4,
          ),
        ),
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Actualizar tienda',
            onPressed: _loading ? null : () => _load(),
            icon: AdaptiveIcon(Icons.refresh_rounded, color: colors.primary),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colors.primary))
          : _error != null
              ? _buildError(colors)
              : RefreshIndicator(
                  color: colors.primary,
                  onRefresh: _load,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                          child: TextField(
                            onChanged: (v) =>
                                setState(() => _searchQuery = v.trim()),
                            style: TextStyle(color: colors.text, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Buscar en la tienda...',
                              hintStyle: TextStyle(color: colors.subtext),
                              prefixIcon: AdaptiveIcon(Icons.search_rounded,
                                  color: colors.subtext, size: 20),
                              filled: true,
                              fillColor: colors.card,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.border),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(child: _walletCard(colors)),
                      if (_tab == 0)
                        SliverToBoxAdapter(child: _newsCard(colors)),
                      SliverToBoxAdapter(child: _tabs(colors)),
                      if (_tab == 0) ..._catalogSlivers(colors),
                      if (_tab == 1) ..._inventorySlivers(colors),
                      if (_tab == 2) ..._profileSlivers(colors),
                      const SliverToBoxAdapter(child: SizedBox(height: 30)),
                    ],
                  ),
                ),
    );
  }

  Widget _buildError(AppColors colors) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AdaptiveIcon(Icons.cloud_off_rounded, size: 44, color: colors.subtext),
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.text)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _load(),
              icon: const AdaptiveIcon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ]),
        ),
      );

  Widget _walletCard(AppColors colors) => Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.primary.withValues(alpha: 0.22), colors.card],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: colors.primary.withValues(alpha: 0.48)),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(17),
            ),
            child: AdaptiveIcon(Icons.diamond_rounded, color: colors.primary, size: 29),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tu cartera',
                  style: TextStyle(color: colors.subtext, fontSize: 12)),
              const SizedBox(height: 2),
              Text('$_balance Esmeraldas',
                  style: TextStyle(
                      color: colors.text,
                      fontSize: 21,
                      fontWeight: FontWeight.w900)),
            ]),
          ),
          OutlinedButton(
            onPressed: _showAdRewardStatus,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.primary,
              side: BorderSide(color: colors.primary.withValues(alpha: 0.65)),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            ),
            child: const Text('Anuncios',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ]),
      );

  Widget _tabs(AppColors colors) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
        child: Row(children: [
          _tabButton('Tienda', 0, Icons.storefront_rounded, colors),
          const SizedBox(width: 8),
          _tabButton('Colección', 1, Icons.inventory_2_outlined, colors),
          const SizedBox(width: 8),
          _tabButton('Mi perfil', 2, Icons.account_circle_outlined, colors),
        ]),
      );

  Widget _newsCard(AppColors colors) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
        child: Material(
          color: colors.card,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KiruxNewsScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: colors.border),
              ),
              child: Row(children: [
                AdaptiveIcon(Icons.play_circle_fill_rounded,
                    color: colors.primary, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Novedades en Kirux',
                          style: TextStyle(
                              color: colors.text, fontWeight: FontWeight.w900)),
                      Text('Mira el anuncio de las Esmeraldas',
                          style:
                              TextStyle(color: colors.subtext, fontSize: 11)),
                    ],
                  ),
                ),
                AdaptiveIcon(Icons.chevron_right_rounded, color: colors.subtext),
              ]),
            ),
          ),
        ),
      );

  Widget _tabButton(String label, int index, IconData icon, AppColors colors) {
    final selected = _tab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.card,
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: selected ? colors.primary : colors.border),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AdaptiveIcon(icon,
                size: 19, color: selected ? colors.onPrimary : colors.subtext),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? colors.onPrimary : colors.subtext)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _catalogSlivers(AppColors colors) {
    final query = _searchQuery.toLowerCase();
    final visible = _catalog.where((item) {
      if (_category != 'all' && item['category'] != _category) return false;
      if (query.isEmpty) return true;
      final name = (item['name'] ?? '').toString().toLowerCase();
      final desc = (item['description'] ?? '').toString().toLowerCase();
      return name.contains(query) || desc.contains(query);
    }).toList();
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 760 ? 3 : 2;
    return [
      SliverToBoxAdapter(
        child: SizedBox(
          height: 48,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            children: _categories.entries.map((entry) {
              final active = _category == entry.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(entry.value),
                  selected: active,
                  onSelected: (_) => setState(() => _category = entry.key),
                  selectedColor: colors.primary,
                  labelStyle: TextStyle(
                      color: active ? colors.onPrimary : colors.text,
                      fontWeight: FontWeight.w700),
                  side: BorderSide(
                      color: active ? colors.primary : colors.border),
                  backgroundColor: colors.card,
                ),
              );
            }).toList(),
          ),
        ),
      ),
      if (visible.isEmpty)
        SliverToBoxAdapter(
            child:
                _empty('Todavía no hay artículos en esta categoría.', colors))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          sliver: SliverGrid.builder(
            itemCount: visible.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 11,
              crossAxisSpacing: 11,
              childAspectRatio: width < 360 ? 0.66 : 0.72,
            ),
            itemBuilder: (_, index) => _catalogItem(visible[index], colors),
          ),
        ),
    ];
  }

  Widget _catalogItem(Map<String, dynamic> item, AppColors colors) {
    final id = item['id']?.toString() ?? '';
    final category = item['category']?.toString() ?? '';
    final owned = _ownedIds.contains(id);
    final isSubscription = category == 'subscription';
    final busy = _busyItem == id;
    final iconName = category.toLowerCase();
    final IconData icon;
    switch (iconName) {
      case 'frame':
      case 'marco':
        icon = Icons.account_circle_rounded;
        break;
      case 'theme':
      case 'design':
      case 'diseño':
        icon = Icons.layers_rounded;
        break;
      case 'effect':
      case 'efecto':
        icon = Icons.auto_awesome_rounded;
        break;
      case 'font':
      case 'fuente':
      case 'typography':
        icon = Icons.text_fields_rounded;
        break;
      case 'sticker':
      case 'pegatina':
        icon = Icons.emoji_emotions_rounded;
        break;
      case 'subscription':
        icon = Icons.workspace_premium_rounded;
        break;
      default:
        icon = Icons.diamond_rounded;
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.cardElevated, colors.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          colors.primary.withValues(alpha: 0.24),
                          colors.surface.withValues(alpha: 0.86),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 10,
                  child: AdaptiveIcon(Icons.auto_awesome_rounded,
                      size: 15, color: colors.primary.withValues(alpha: 0.72)),
                ),
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: colors.card.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(
                        color: colors.primary.withValues(alpha: 0.55)),
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.13),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: AdaptiveIcon(icon, color: colors.primary, size: 30),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            item['name']?.toString() ?? 'Artículo',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w900, fontSize: 13),
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 2,
            child: Text(
              item['description']?.toString() ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: colors.subtext, fontSize: 10.5, height: 1.25),
            ),
          ),
          Row(
            children: [
              AdaptiveIcon(Icons.diamond_rounded, size: 16, color: colors.primary),
              const SizedBox(width: 3),
              Text('${item['price'] ?? 0}',
                  style: TextStyle(
                      color: colors.text, fontWeight: FontWeight.w900)),
              const Spacer(),
              if (owned && !isSubscription)
                AdaptiveIcon(Icons.check_circle_rounded,
                    color: colors.primary, size: 20)
              else
                SizedBox(
                  height: 34,
                  child: FilledButton(
                    onPressed: _busyItem == null ? () => _buy(item) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      minimumSize: const Size(0, 34),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: busy
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: colors.onPrimary))
                        : Text(isSubscription ? 'Activar' : 'Obtener',
                            style: const TextStyle(
                                fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _inventorySlivers(AppColors colors) {
    if (_inventory.isEmpty) {
      return [
        SliverToBoxAdapter(
            child: _empty(
                'Tu colección está vacía. Explora la tienda para encontrar marcos, diseños y más.',
                colors))
      ];
    }
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text('${_inventory.length} artículos',
              style: TextStyle(
                  color: colors.subtext, fontWeight: FontWeight.w700)),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        sliver: SliverList.separated(
          itemCount: _inventory.length,
          separatorBuilder: (_, __) => const SizedBox(height: 9),
          itemBuilder: (_, index) {
            final item = _inventory[index];
            final category = item['category']?.toString();
            final equipped = _isEquipped(item);
            return Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: colors.border)),
              child: Row(children: [
                SizedBox(
                    width: 38,
                    child: Center(
                        child: Text(item['icon']?.toString() ?? '✦',
                            style: const TextStyle(fontSize: 23)))),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(item['name']?.toString() ?? '',
                          style: TextStyle(
                              color: colors.text, fontWeight: FontWeight.w800)),
                      Text(_categories[category] ?? 'Artículo',
                          style:
                              TextStyle(color: colors.subtext, fontSize: 11)),
                    ])),
                if (category == 'sticker')
                  OutlinedButton(
                    onPressed: () => _toggleSticker(item),
                    child: Text(_maps(_draft['stickers'])
                            .any((s) => s['itemId'] == item['id'])
                        ? 'Quitar'
                        : 'Colocar'),
                  )
                else
                  OutlinedButton(
                    onPressed: category == 'subscription'
                        ? null
                        : () => _selectEquipment(item),
                    child: Text(equipped ? 'Equipada' : 'Equipar'),
                  ),
              ]),
            );
          },
        ),
      ),
    ];
  }

  bool _isEquipped(Map<String, dynamic> item) {
    final id = item['id'];
    final category = item['category'];
    if (category == 'frame') return _map(_equipped['frame'])['id'] == id;
    if (category == 'theme') return _map(_equipped['theme'])['id'] == id;
    if (category == 'effect') return _map(_equipped['effect'])['id'] == id;
    if (category == 'font') return _map(_equipped['font'])['id'] == id;
    return _maps(_equipped['stickers'])
        .any((sticker) => sticker['itemId'] == id);
  }

  List<Widget> _profileSlivers(AppColors colors) {
    final frame = _findItem(_draft['frameId']);
    final theme = _findItem(_draft['themeId']);
    final effect = _findItem(_draft['effectId']);
    final font = _findItem(_draft['fontId']);
    final metadata = _map(theme?['metadata']);
    final palette =
        metadata['colors'] is List ? (metadata['colors'] as List) : const [];
    final previewA =
        _hexColor(palette.isNotEmpty ? palette[0] : null, colors.card);
    final previewB =
        _hexColor(palette.length > 1 ? palette[1] : null, colors.primary);
    final frameMeta = _map(frame?['metadata']);
    final frameColors =
        frameMeta['colors'] is List ? (frameMeta['colors'] as List) : const [];
    final frameColor = _hexColor(
        frameColors.isNotEmpty ? frameColors.first : null, colors.primary);
    final fontFamily = _map(font?['metadata'])['fontFamily']?.toString();
    final stickers = _maps(_draft['stickers']);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text('Vista previa de tu perfil',
              style: TextStyle(
                  color: colors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w900)),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(builder: (context, constraints) {
            final size = Size(constraints.maxWidth, 210);
            return Container(
              height: size.height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: colors.border)),
              child: Stack(children: [
                Positioned.fill(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                colors: [previewA, previewB],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight)))),
                Positioned(
                    left: 18,
                    bottom: 17,
                    child: Row(children: [
                      Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: frameColor, width: 4),
                              boxShadow: [
                                BoxShadow(
                                    color: frameColor.withValues(alpha: .45),
                                    blurRadius: 15)
                              ]),
                          child: const CircleAvatar(
                              child: AdaptiveIcon(Icons.person_rounded, size: 34))),
                      const SizedBox(width: 12),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tu nombre',
                                style: TextStyle(
                                    fontFamily: fontFamily,
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900)),
                            Text('Tu descripción',
                                style: TextStyle(
                                    fontFamily: fontFamily,
                                    color: Colors.white.withValues(alpha: .82),
                                    fontSize: 13)),
                          ]),
                    ])),
                if (effect != null)
                  Positioned(
                      right: 16,
                      top: 14,
                      child: AdaptiveIcon(Icons.auto_awesome_rounded,
                          size: 29,
                          color: colors.onPrimary.withValues(alpha: .95))),
                for (final sticker in stickers)
                  Positioned(
                    left: ((sticker['x'] as num?)?.toDouble() ?? .5) *
                            size.width -
                        19,
                    top: ((sticker['y'] as num?)?.toDouble() ?? .5) *
                            size.height -
                        19,
                    child: GestureDetector(
                      onPanUpdate: (details) => _moveSticker(
                          sticker['itemId'].toString(), details.delta, size),
                      child: Transform.rotate(
                        angle:
                            (((sticker['rotation'] as num?)?.toDouble() ?? 0) *
                                3.1415926535 /
                                180),
                        child: Text(_stickerEmoji(sticker['itemId']),
                            style: const TextStyle(fontSize: 30, shadows: [
                              Shadow(color: Colors.black45, blurRadius: 8)
                            ])),
                      ),
                    ),
                  ),
                Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .38),
                            borderRadius: BorderRadius.circular(99)),
                        child: const Text('Arrastra tus pegatinas',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)))),
              ]),
            );
          }),
        ),
      ),
      SliverToBoxAdapter(
          child: _slotPicker('Marco de avatar', 'frameId', 'frame', colors)),
      SliverToBoxAdapter(
          child: _slotPicker('Diseño del perfil', 'themeId', 'theme', colors)),
      SliverToBoxAdapter(
          child: _slotPicker('Efecto', 'effectId', 'effect', colors)),
      SliverToBoxAdapter(
          child: _slotPicker(
              'Fuente de nombre y descripción', 'fontId', 'font', colors)),
      SliverToBoxAdapter(child: _stickerPicker(colors)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: FilledButton.icon(
            onPressed: _saving ? null : () => _save(),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const AdaptiveIcon(Icons.check_rounded),
            label: Text(_saving ? 'Guardando…' : 'Guardar mi perfil'),
            style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                minimumSize: const Size.fromHeight(50)),
          ),
        ),
      ),
    ];
  }

  Map<String, dynamic>? _findItem(dynamic id) {
    if (id == null) return null;
    for (final item in _inventory) {
      if (item['id'].toString() == id.toString()) return item;
    }
    return null;
  }

  String _stickerEmoji(dynamic id) {
    final item = _findItem(id);
    return _map(item?['metadata'])['emoji']?.toString() ??
        item?['icon']?.toString() ??
        '✨';
  }

  Widget _slotPicker(
      String title, String field, String category, AppColors colors) {
    final items =
        _inventory.where((item) => item['category'] == category).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(color: colors.text, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text('Aún no tienes artículos de este tipo.',
              style: TextStyle(color: colors.subtext, fontSize: 12))
        else
          Wrap(spacing: 7, runSpacing: 7, children: [
            ChoiceChip(
              label: const Text('Sin equipar'),
              selected: _draft[field] == null,
              onSelected: (_) => setState(() => _draft[field] = null),
              selectedColor: colors.primary,
              backgroundColor: colors.card,
              labelStyle: TextStyle(
                  color: _draft[field] == null ? colors.onPrimary : colors.text,
                  fontSize: 11),
            ),
            ...items.map((item) {
              final selected = _draft[field] == item['id'];
              return ChoiceChip(
                avatar: Text(item['icon']?.toString() ?? '✦',
                    style: const TextStyle(fontSize: 14)),
                label: Text(item['name']?.toString() ?? ''),
                selected: selected,
                onSelected: (_) => setState(
                    () => _draft[field] = selected ? null : item['id']),
                selectedColor: colors.primary,
                backgroundColor: colors.card,
                labelStyle: TextStyle(
                    color: selected ? colors.onPrimary : colors.text,
                    fontSize: 11),
              );
            }),
          ]),
      ]),
    );
  }

  Widget _stickerPicker(AppColors colors) {
    final items =
        _inventory.where((item) => item['category'] == 'sticker').toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Pegatinas del perfil',
            style: TextStyle(color: colors.text, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text('Tócalas para colocarlas y arrástralas en la vista previa.',
            style: TextStyle(color: colors.subtext, fontSize: 12)),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text('Las pegatinas que compres aparecerán aquí.',
              style: TextStyle(color: colors.subtext, fontSize: 12))
        else
          Wrap(
              spacing: 7,
              runSpacing: 7,
              children: items.map((item) {
                final selected = _maps(_draft['stickers'])
                    .any((s) => s['itemId'] == item['id']);
                return FilterChip(
                  avatar: Text(item['icon']?.toString() ?? '✨'),
                  label: Text(item['name']?.toString() ?? ''),
                  selected: selected,
                  onSelected: (_) => _toggleSticker(item),
                  selectedColor: colors.primary.withValues(alpha: .35),
                  backgroundColor: colors.card,
                  labelStyle: TextStyle(color: colors.text, fontSize: 11),
                );
              }).toList()),
      ]),
    );
  }

  Widget _empty(String text, AppColors colors) => Padding(
        padding: const EdgeInsets.fromLTRB(30, 74, 30, 90),
        child: Column(children: [
          Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .12),
                  shape: BoxShape.circle),
              child: AdaptiveIcon(Icons.diamond_outlined,
                  color: colors.primary, size: 34)),
          const SizedBox(height: 14),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.subtext, height: 1.4)),
        ]),
      );
}
