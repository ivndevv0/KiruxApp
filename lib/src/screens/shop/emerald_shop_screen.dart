import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../services/api/emeralds_api.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import 'kirux_news_screen.dart';

class EmeraldShopScreen extends StatefulWidget {
  const EmeraldShopScreen({super.key});

  @override
  State<EmeraldShopScreen> createState() => _EmeraldShopScreenState();
}

class _EmeraldShopScreenState extends State<EmeraldShopScreen> {
  static const _heroAsset = 'assets/images/shop/store_hero.jpg';
  static const _badgesAsset = 'assets/images/shop/store_badges.jpg';
  static const _themesAsset = 'assets/images/shop/store_themes.jpg';
  static const _framesAsset = 'assets/images/shop/store_frames.jpg';

  static const _categoryLabels = <String, String>{
    'all': 'Todo',
    'badge': 'Insignias',
    'insignia': 'Insignias',
    'frame': 'Marcos',
    'marco': 'Marcos',
    'theme': 'Temas',
    'design': 'Temas',
    'effect': 'Efectos',
    'sticker': 'Pegatinas',
    'font': 'Fuentes',
    'subscription': 'Suscripción',
    'other': 'Otros',
  };

  static const _preferredCategoryOrder = <String>[
    'all',
    'badge',
    'frame',
    'theme',
    'effect',
    'sticker',
    'font',
    'subscription',
  ];

  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _catalog = const [];
  List<Map<String, dynamic>> _inventory = const [];
  List<Map<String, dynamic>> _history = const [];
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      final rawHistory = mine['history'] ?? mine['transactions'];
      if (!mounted) return;
      setState(() {
        _catalog = _maps(values[0]);
        _inventory = _maps(mine['inventory']);
        _history = _maps(rawHistory);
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
    HapticFeedback.lightImpact();
    setState(() => _busyItem = id);
    try {
      final result = await EmeraldsApi.purchase(id);
      if (!mounted) return;
      setState(
        () => _balance = (result['balance'] as num?)?.toInt() ?? _balance,
      );
      await _load(showLoading: false);
      if (mounted) {
        _message('¡Listo! Ya tienes ${item['name'] ?? 'este artículo'}.');
      }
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
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
  }

  Future<void> _selectEquipment(
    Map<String, dynamic> item, {
    bool autoSave = false,
  }) async {
    final category = item['category']?.toString();
    final id = item['id']?.toString();
    final slot = const <String, String>{
      'frame': 'frameId',
      'theme': 'themeId',
      'effect': 'effectId',
      'font': 'fontId',
    }[category];
    if (slot == null || id == null) return;
    HapticFeedback.selectionClick();
    setState(() => _draft[slot] = _draft[slot] == id ? null : id);
    if (autoSave) {
      await _save(showMessage: true);
    }
  }

  Future<void> _toggleSticker(
    Map<String, dynamic> item, {
    bool autoSave = false,
  }) async {
    final id = item['id']?.toString();
    if (id == null) return;
    HapticFeedback.selectionClick();
    final stickers = _maps(_draft['stickers']);
    final existing = stickers.indexWhere((sticker) => sticker['itemId'] == id);
    if (existing >= 0) {
      stickers.removeAt(existing);
    } else {
      if (stickers.length >= 8) {
        _message('Puedes colocar hasta 8 pegatinas.');
        return;
      }
      const positions = [0.22, 0.78, 0.5, 0.34, 0.66, 0.17, 0.83, 0.5];
      stickers.add({
        'itemId': id,
        'x': positions[stickers.length],
        'y': stickers.length.isEven ? 0.22 : 0.7,
        'rotation': 0,
      });
    }
    setState(() => _draft['stickers'] = stickers);
    if (autoSave) {
      await _save(showMessage: true);
    }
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

  String _itemImageUrl(Map<String, dynamic> item) {
    final metadata = _map(item['metadata']);
    final raw = (item['imageUrl'] ??
                item['image_url'] ??
                item['image'] ??
                metadata['imageUrl'] ??
                metadata['image_url'])
            ?.toString()
            .trim() ??
        '';
    return raw.isEmpty ? '' : UrlHelper.fixMediaUrl(raw);
  }

  String _fallbackAssetFor(Map<String, dynamic> item) {
    final category = (item['category'] ?? '').toString().toLowerCase();
    final name = (item['name'] ?? '').toString().toLowerCase();
    final combined = '$category $name';

    if (combined.contains('badge') ||
        combined.contains('insignia') ||
        combined.contains('verific') ||
        combined.contains('subscription') ||
        combined.contains('vip') ||
        combined.contains('pro')) {
      return _badgesAsset;
    }
    if (combined.contains('frame') ||
        combined.contains('marco') ||
        combined.contains('border') ||
        combined.contains('borde') ||
        combined.contains('avatar')) {
      return _framesAsset;
    }
    if (combined.contains('theme') ||
        combined.contains('tema') ||
        combined.contains('design') ||
        combined.contains('diseño') ||
        combined.contains('color') ||
        combined.contains('font') ||
        combined.contains('fuente') ||
        combined.contains('effect') ||
        combined.contains('efecto')) {
      return _themesAsset;
    }
    return _heroAsset;
  }

  String _categoryLabel(String key) {
    final normalized = key.trim().toLowerCase();
    if (_categoryLabels.containsKey(normalized)) {
      return _categoryLabels[normalized]!;
    }
    if (normalized.isEmpty) return 'Otros';
    return normalized[0].toUpperCase() + normalized.substring(1);
  }

  List<MapEntry<String, String>> _availableCategories() {
    final found = <String>{};
    for (final item in _catalog) {
      final cat = (item['category'] ?? '').toString().trim().toLowerCase();
      if (cat.isNotEmpty) found.add(cat);
    }

    if (found.isEmpty) {
      return const [
        MapEntry('all', 'Todo'),
        MapEntry('badge', 'Insignias'),
        MapEntry('frame', 'Marcos'),
        MapEntry('theme', 'Temas'),
        MapEntry('other', 'Otros'),
      ];
    }

    final ordered = <String>['all'];
    for (final key in _preferredCategoryOrder) {
      if (key != 'all' && found.contains(key)) {
        ordered.add(key);
      }
    }
    for (final key in found) {
      if (!ordered.contains(key)) {
        ordered.add(key);
      }
    }
    return ordered.map((k) => MapEntry(k, _categoryLabel(k))).toList();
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

  bool _isDraftEquipped(Map<String, dynamic> item) {
    final id = item['id'];
    final category = item['category'];
    if (category == 'frame') return _draft['frameId'] == id;
    if (category == 'theme') return _draft['themeId'] == id;
    if (category == 'effect') return _draft['effectId'] == id;
    if (category == 'font') return _draft['fontId'] == id;
    if (category == 'sticker') {
      return _maps(_draft['stickers']).any((s) => s['itemId'] == id);
    }
    return false;
  }

  int get _equippedCount {
    int count = 0;
    if (_map(_equipped['frame'])['id'] != null) count++;
    if (_map(_equipped['theme'])['id'] != null) count++;
    if (_map(_equipped['effect'])['id'] != null) count++;
    if (_map(_equipped['font'])['id'] != null) count++;
    count += _maps(_equipped['stickers']).length;
    return count;
  }

  Color _hairline(AppColors colors) => colors.isDark
      ? Colors.white.withValues(alpha: 0.09)
      : Colors.black.withValues(alpha: 0.07);

  Color _glassFill(AppColors colors) => colors.isDark
      ? Colors.white.withValues(alpha: 0.05)
      : Colors.black.withValues(alpha: 0.035);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? _buildLoading(colors)
            : _error != null
                ? _buildError(colors)
                : RefreshIndicator(
                    color: colors.primary,
                    backgroundColor: colors.card,
                    onRefresh: () => _load(showLoading: false),
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(child: _buildHeader(colors)),
                        SliverToBoxAdapter(child: _buildSegmentedBar(colors)),
                        if (_tab == 0) ..._catalogSlivers(colors),
                        if (_tab == 1) ..._inventorySlivers(colors),
                        if (_tab == 2) ..._emeraldsAndProfileSlivers(colors),
                        const SliverToBoxAdapter(child: SizedBox(height: 110)),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildLoading(AppColors colors) {
    return Column(
      children: [
        _buildHeader(colors),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Cargando Tienda Kirux...',
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(AppColors colors) {
    final canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          if (canPop) ...[
            _glassIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => Navigator.of(context).maybePop(),
              colors: colors,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tienda Kirux',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Colección oficial de Esmeraldas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _buildWalletPill(colors),
        ],
      ),
    );
  }

  Widget _glassIconButton({
    required IconData icon,
    required VoidCallback onTap,
    required AppColors colors,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: _glassFill(colors),
          shape: BoxShape.circle,
          border: Border.all(color: _hairline(colors)),
        ),
        child: Center(
          child: AdaptiveIcon(icon, color: colors.text, size: 18),
        ),
      ),
    );
  }

  Widget _buildWalletPill(AppColors colors) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _showWalletInfoSheet(colors);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: colors.isDark
              ? colors.primary.withValues(alpha: 0.14)
              : colors.primary.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: colors.primary.withValues(alpha: colors.isDark ? 0.35 : 0.28),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(
              Icons.diamond_rounded,
              color: colors.primary,
              size: 16,
            ),
            const SizedBox(width: 5),
            Text(
              '$_balance',
              style: TextStyle(
                color: colors.text,
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Recargar',
                style: TextStyle(
                  color: colors.onPrimary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedBar(AppColors colors) {
    const labels = ['Catálogo', 'Mi Inventario', 'Esmeraldas'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _glassFill(colors),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _hairline(colors)),
        ),
        child: Row(
          children: List.generate(labels.length, (index) {
            final selected = _tab == index;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  if (_tab == index) return;
                  HapticFeedback.selectionClick();
                  setState(() => _tab = index);
                },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                  decoration: BoxDecoration(
                    color: selected ? colors.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: selected
                        ? Border.all(color: _hairline(colors))
                        : null,
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: colors.isDark ? 0.35 : 0.08,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          labels[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? colors.text : colors.subtext,
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (index == 1 && _inventory.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5.5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.primary.withValues(alpha: 0.16)
                                : colors.subtext.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_inventory.length}',
                            style: TextStyle(
                              color: selected ? colors.primary : colors.subtext,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildHeroBanner(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const KiruxNewsScreen()),
        ),
        child: Container(
          height: 178,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: colors.isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: colors.isDark ? 0.45 : 0.14,
                ),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                _heroAsset,
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.56, 1.0],
                    colors: [
                      const Color(0xFF040A07).withValues(alpha: 0.90),
                      const Color(0xFF040A07).withValues(alpha: 0.52),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AdaptiveIcon(
                                Icons.auto_awesome_rounded,
                                color: colors.primaryLight,
                                size: 12,
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'COLECCIÓN KIRUX',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: 0.68,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Colección Kirux',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Personaliza tu perfil con esmeraldas',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AdaptiveIcon(
                                Icons.play_circle_fill_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Ver novedades',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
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

  Widget _buildSearchBar(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _searchQuery = v.trim()),
        style: TextStyle(
          color: colors.text,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Buscar en la tienda...',
          hintStyle: TextStyle(
            color: colors.subtext.withValues(alpha: 0.8),
            fontSize: 14,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: AdaptiveIcon(
              Icons.search_rounded,
              color: colors.subtext,
              size: 20,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: AdaptiveIcon(
                    Icons.close_rounded,
                    color: colors.subtext,
                    size: 18,
                  ),
                ),
          filled: true,
          fillColor: _glassFill(colors),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: _hairline(colors)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: _hairline(colors)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: colors.primary.withValues(alpha: 0.7),
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _catalogSlivers(AppColors colors) {
    final categories = _availableCategories();
    final activeCategory =
        categories.any((c) => c.key == _category) ? _category : 'all';
    final query = _searchQuery.toLowerCase();

    final visible = _catalog.where((item) {
      final cat = (item['category'] ?? '').toString().trim().toLowerCase();
      if (activeCategory != 'all' && cat != activeCategory) return false;
      if (query.isEmpty) return true;
      final name = (item['name'] ?? '').toString().toLowerCase();
      final desc = (item['description'] ?? '').toString().toLowerCase();
      return name.contains(query) ||
          desc.contains(query) ||
          _categoryLabel(cat).toLowerCase().contains(query);
    }).toList();

    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 760 ? 3 : 2;

    return [
      SliverToBoxAdapter(child: _buildHeroBanner(colors)),
      SliverToBoxAdapter(child: _buildSearchBar(colors)),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              final entry = categories[index];
              final active = activeCategory == entry.key;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _category = entry.key);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: active ? colors.primary : _glassFill(colors),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: active ? colors.primary : _hairline(colors),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        color: active ? colors.onPrimary : colors.text,
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 14)),
      if (visible.isEmpty)
        SliverToBoxAdapter(
          child: _empty(
            _searchQuery.isNotEmpty
                ? 'No encontramos artículos para "$_searchQuery".'
                : 'Todavía no hay artículos en esta categoría.',
            colors,
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          sliver: SliverGrid.builder(
            itemCount: visible.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: width < 360 ? 0.64 : 0.70,
            ),
            itemBuilder: (_, index) => _catalogItemCard(visible[index], colors),
          ),
        ),
    ];
  }

  Widget _itemArtwork(Map<String, dynamic> item, AppColors colors) {
    final imageUrl = _itemImageUrl(item);
    final fallbackAsset = _fallbackAssetFor(item);

    if (imageUrl.isEmpty) {
      return Image.asset(
        fallbackAsset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => Image.asset(
        fallbackAsset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }

  Widget _catalogItemCard(Map<String, dynamic> item, AppColors colors) {
    final id = item['id']?.toString() ?? '';
    final category = (item['category'] ?? '').toString().toLowerCase();
    final owned = _ownedIds.contains(id);
    final equipped = owned && _isEquipped(item);
    final isSubscription = category == 'subscription';
    final busy = _busyItem == id;
    final price = item['price'] ?? 0;

    return GestureDetector(
      onTap: () => _showItemDetailSheet(item, colors),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: equipped
                ? colors.primary.withValues(alpha: 0.55)
                : _hairline(colors),
            width: equipped ? 1.3 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: colors.isDark ? 0.28 : 0.06,
              ),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 11,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _itemArtwork(item, colors),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.55, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.25),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.54),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Text(
                        _categoryLabel(category),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ),
                  if (owned && !isSubscription)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: equipped
                              ? colors.primary
                              : Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: equipped
                                ? colors.primary
                                : Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AdaptiveIcon(
                              Icons.check_rounded,
                              size: 11,
                              color:
                                  equipped ? colors.onPrimary : colors.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              equipped ? 'Activa' : 'Tuyo',
                              style: TextStyle(
                                color:
                                    equipped ? colors.onPrimary : Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 9,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name']?.toString() ?? 'Artículo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        letterSpacing: -0.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Expanded(
                      child: Text(
                        item['description']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 11,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(
                              alpha: colors.isDark ? 0.14 : 0.11,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AdaptiveIcon(
                                Icons.diamond_rounded,
                                size: 13,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$price',
                                style: TextStyle(
                                  color: colors.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (owned && !isSubscription)
                          GestureDetector(
                            onTap: _saving
                                ? null
                                : () {
                                    if (category == 'sticker') {
                                      _toggleSticker(item, autoSave: true);
                                    } else {
                                      _selectEquipment(item, autoSave: true);
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: equipped
                                    ? colors.primary.withValues(alpha: 0.15)
                                    : _glassFill(colors),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: equipped
                                      ? colors.primary.withValues(alpha: 0.5)
                                      : _hairline(colors),
                                ),
                              ),
                              child: Text(
                                equipped ? 'Quitar' : 'Equipar',
                                style: TextStyle(
                                  color: equipped
                                      ? colors.primary
                                      : colors.text,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: _busyItem == null ? () => _buy(item) : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6.5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: busy
                                  ? SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.onPrimary,
                                      ),
                                    )
                                  : Text(
                                      isSubscription ? 'Activar' : 'Obtener',
                                      style: TextStyle(
                                        color: colors.onPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showItemDetailSheet(Map<String, dynamic> item, AppColors colors) {
    final id = item['id']?.toString() ?? '';
    final category = (item['category'] ?? '').toString().toLowerCase();
    final owned = _ownedIds.contains(id);
    final equipped = owned && _isEquipped(item);
    final isSubscription = category == 'subscription';
    final price = item['price'] ?? 0;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _hairline(colors)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 210,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _itemArtwork(item, colors),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.15),
                              colors.card.withValues(alpha: 0.92),
                            ],
                            stops: const [0.45, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () => Navigator.of(sheetCtx).pop(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: AdaptiveIcon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _categoryLabel(category),
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Spacer(),
                          AdaptiveIcon(
                            Icons.diamond_rounded,
                            color: colors.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$price Esmeraldas',
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item['name']?.toString() ?? 'Artículo',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      if ((item['description']?.toString() ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item['description'].toString(),
                          style: TextStyle(
                            color: colors.subtext,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            if (owned && !isSubscription) {
                              if (category == 'sticker') {
                                _toggleSticker(item, autoSave: true);
                              } else {
                                _selectEquipment(item, autoSave: true);
                              }
                            } else {
                              _buy(item);
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            owned && !isSubscription
                                ? (equipped
                                    ? 'Quitar del perfil'
                                    : 'Equipar en mi perfil')
                                : (isSubscription
                                    ? 'Activar por $price Esmeraldas'
                                    : 'Obtener por $price Esmeraldas'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showWalletInfoSheet(AppColors colors) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _hairline(colors)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: AdaptiveIcon(
                          Icons.diamond_rounded,
                          color: colors.primary,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tu saldo actual',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '$_balance Esmeraldas',
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _load(showLoading: false);
                      },
                      icon: AdaptiveIcon(
                        Icons.refresh_rounded,
                        color: colors.primary,
                      ),
                      tooltip: 'Actualizar saldo',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Cómo conseguir más Esmeraldas',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Participa en la comunidad de Kirux, publica contenido y completa eventos especiales para acumular Esmeraldas y desbloquear insignias, marcos y temas exclusivos.',
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const KiruxNewsScreen(),
                        ),
                      );
                    },
                    icon: const AdaptiveIcon(Icons.play_circle_fill_rounded),
                    label: const Text(
                      'Ver novedades de Esmeraldas',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _inventorySlivers(AppColors colors) {
    if (_inventory.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _empty(
            'Tu inventario está vacío. Explora el catálogo para desbloquear marcos, insignias y temas exclusivos.',
            colors,
            actionLabel: 'Explorar catálogo',
            onAction: () => setState(() => _tab = 0),
          ),
        ),
      ];
    }

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Row(
            children: [
              Text(
                '${_inventory.length} ${_inventory.length == 1 ? 'artículo' : 'artículos'}',
                style: TextStyle(
                  color: colors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              Text(
                '$_equippedCount activos',
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverList.separated(
          itemCount: _inventory.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final item = _inventory[index];
            final category = (item['category'] ?? '').toString().toLowerCase();
            final equipped = _isEquipped(item) || _isDraftEquipped(item);
            final isSubscription = category == 'subscription';

            return Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: equipped
                      ? colors.primary.withValues(alpha: 0.45)
                      : _hairline(colors),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 58,
                      height: 58,
                      child: _itemArtwork(item, colors),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? 'Artículo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Text(
                              _categoryLabel(category),
                              style: TextStyle(
                                color: colors.subtext,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (equipped) ...[
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Equipada',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isSubscription)
                    GestureDetector(
                      onTap: _saving
                          ? null
                          : () {
                              if (category == 'sticker') {
                                _toggleSticker(item, autoSave: true);
                              } else {
                                _selectEquipment(item, autoSave: true);
                              }
                            },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: equipped
                              ? _glassFill(colors)
                              : colors.primary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: equipped
                                ? _hairline(colors)
                                : colors.primary,
                          ),
                        ),
                        child: Text(
                          category == 'sticker'
                              ? (equipped ? 'Quitar' : 'Colocar')
                              : (equipped ? 'Quitar' : 'Equipar'),
                          style: TextStyle(
                            color: equipped ? colors.text : colors.onPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _emeraldsAndProfileSlivers(AppColors colors) {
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
      frameColors.isNotEmpty ? frameColors.first : null,
      colors.primary,
    );
    final previewTextColor =
        previewA.computeLuminance() > 0.55 ? Colors.black : Colors.white;
    final fontFamily = _map(font?['metadata'])['fontFamily']?.toString();
    final stickers = _maps(_draft['stickers']);

    return [
      SliverToBoxAdapter(child: _walletSummaryCard(colors)),
      if (_history.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Text(
              'Historial de Esmeraldas',
              style: TextStyle(
                color: colors.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: _history.length > 10 ? 10 : _history.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, index) => _historyRow(_history[index], colors),
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Row(
            children: [
              Text(
                'Personalizar mi perfil',
                style: TextStyle(
                  color: colors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              Text(
                'Vista previa',
                style: TextStyle(
                  color: colors.subtext,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, 210);
              return Container(
                height: size.height,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _hairline(colors)),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: previewA),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 6,
                      child: ColoredBox(color: previewB),
                    ),
                    Positioned(
                      left: 18,
                      bottom: 18,
                      child: Row(
                        children: [
                          Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: frameColor, width: 3),
                            ),
                            child: CircleAvatar(
                              backgroundColor: colors.surface,
                              child: AdaptiveIcon(
                                Icons.person_rounded,
                                color: colors.subtext,
                                size: 34,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tu nombre',
                                style: TextStyle(
                                  fontFamily: fontFamily,
                                  color: previewTextColor,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'Tu descripción',
                                style: TextStyle(
                                  fontFamily: fontFamily,
                                  color:
                                      previewTextColor.withValues(alpha: 0.75),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (effect != null)
                      Positioned(
                        right: 16,
                        top: 14,
                        child: AdaptiveIcon(
                          Icons.bolt_rounded,
                          size: 24,
                          color: previewTextColor,
                        ),
                      ),
                    for (final sticker in stickers)
                      Positioned(
                        left: ((sticker['x'] as num?)?.toDouble() ?? 0.5) *
                                size.width -
                            19,
                        top: ((sticker['y'] as num?)?.toDouble() ?? 0.5) *
                                size.height -
                            19,
                        child: GestureDetector(
                          onPanUpdate: (details) => _moveSticker(
                            sticker['itemId'].toString(),
                            details.delta,
                            size,
                          ),
                          child: Transform.rotate(
                            angle: (((sticker['rotation'] as num?)
                                        ?.toDouble() ??
                                    0) *
                                3.1415926535 /
                                180),
                            child: Text(
                              _stickerEmoji(sticker['itemId']),
                              style: const TextStyle(fontSize: 30),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.card.withValues(alpha: 0.85),
                          border: Border.all(color: _hairline(colors)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Arrastra tus pegatinas',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: _slotPicker('Marco de avatar', 'frameId', 'frame', colors),
      ),
      SliverToBoxAdapter(
        child: _slotPicker('Diseño del perfil', 'themeId', 'theme', colors),
      ),
      SliverToBoxAdapter(
        child: _slotPicker('Efecto', 'effectId', 'effect', colors),
      ),
      SliverToBoxAdapter(
        child: _slotPicker(
          'Fuente de nombre y descripción',
          'fontId',
          'font',
          colors,
        ),
      ),
      SliverToBoxAdapter(child: _stickerPicker(colors)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: FilledButton.icon(
            onPressed: _saving ? null : () => _save(),
            icon: _saving
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.onPrimary,
                    ),
                  )
                : const AdaptiveIcon(Icons.check_rounded),
            label: Text(
              _saving ? 'Guardando…' : 'Guardar mi perfil',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _walletSummaryCard(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _hairline(colors)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: AdaptiveIcon(
                      Icons.diamond_rounded,
                      color: colors.primary,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tu cartera Kirux',
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$_balance Esmeraldas',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                _glassIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: () => _load(showLoading: false),
                  colors: colors,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _statTile(
                    label: 'En colección',
                    value: '${_inventory.length}',
                    colors: colors,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statTile(
                    label: 'Equipados',
                    value: '$_equippedCount',
                    colors: colors,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    required AppColors colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _glassFill(colors),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _hairline(colors)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: colors.text,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: colors.subtext,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(Map<String, dynamic> entry, AppColors colors) {
    final amount = (entry['amount'] ?? entry['delta'] ?? 0) as num;
    final positive = amount >= 0;
    final title = (entry['reason'] ??
            entry['description'] ??
            entry['title'] ??
            'Movimiento')
        .toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _hairline(colors)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: (positive ? colors.primary : colors.error)
                  .withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: AdaptiveIcon(
                positive ? Icons.add_rounded : Icons.remove_rounded,
                color: positive ? colors.primary : colors.error,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${positive ? '+' : ''}${amount.toInt()}',
            style: TextStyle(
              color: positive ? colors.primary : colors.error,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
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
        '✦';
  }

  Widget _slotPicker(
    String title,
    String field,
    String category,
    AppColors colors,
  ) {
    final items =
        _inventory.where((item) => item['category'] == category).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(
              'Aún no tienes artículos de este tipo.',
              style: TextStyle(color: colors.subtext, fontSize: 12),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Sin equipar'),
                  selected: _draft[field] == null,
                  onSelected: (_) => setState(() => _draft[field] = null),
                  selectedColor: colors.primary,
                  backgroundColor: colors.card,
                  side: BorderSide(
                    color: _draft[field] == null
                        ? colors.primary
                        : _hairline(colors),
                  ),
                  labelStyle: TextStyle(
                    color:
                        _draft[field] == null ? colors.onPrimary : colors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                ...items.map((item) {
                  final selected = _draft[field] == item['id'];
                  return ChoiceChip(
                    avatar: Text(
                      item['icon']?.toString() ?? '✦',
                      style: const TextStyle(fontSize: 13),
                    ),
                    label: Text(item['name']?.toString() ?? ''),
                    selected: selected,
                    onSelected: (_) => setState(
                      () => _draft[field] = selected ? null : item['id'],
                    ),
                    selectedColor: colors.primary,
                    backgroundColor: colors.card,
                    side: BorderSide(
                      color: selected ? colors.primary : _hairline(colors),
                    ),
                    labelStyle: TextStyle(
                      color: selected ? colors.onPrimary : colors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }),
              ],
            ),
        ],
      ),
    );
  }

  Widget _stickerPicker(AppColors colors) {
    final items =
        _inventory.where((item) => item['category'] == 'sticker').toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pegatinas del perfil',
            style: TextStyle(
              color: colors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tócalas para colocarlas y arrástralas en la vista previa.',
            style: TextStyle(color: colors.subtext, fontSize: 12),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(
              'Las pegatinas que compres aparecerán aquí.',
              style: TextStyle(color: colors.subtext, fontSize: 12),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((item) {
                final selected = _maps(_draft['stickers'])
                    .any((s) => s['itemId'] == item['id']);
                return FilterChip(
                  avatar: Text(item['icon']?.toString() ?? '✦'),
                  label: Text(item['name']?.toString() ?? ''),
                  selected: selected,
                  onSelected: (_) => _toggleSticker(item),
                  selectedColor: colors.primary.withValues(alpha: 0.28),
                  backgroundColor: colors.card,
                  side: BorderSide(
                    color: selected ? colors.primary : _hairline(colors),
                  ),
                  labelStyle: TextStyle(
                    color: colors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildError(AppColors colors) {
    return Column(
      children: [
        _buildHeader(colors),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: _glassFill(colors),
                      shape: BoxShape.circle,
                      border: Border.all(color: _hairline(colors)),
                    ),
                    child: Center(
                      child: AdaptiveIcon(
                        Icons.cloud_off_rounded,
                        size: 32,
                        color: colors.subtext,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _load(),
                    icon: const AdaptiveIcon(Icons.refresh_rounded),
                    label: const Text(
                      'Reintentar',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(
    String text,
    AppColors colors, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 56, 30, 64),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
            ),
            child: Center(
              child: AdaptiveIcon(
                Icons.diamond_outlined,
                color: colors.primary,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.subtext,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
