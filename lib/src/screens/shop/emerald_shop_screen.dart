import 'dart:math' as math;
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

  List<Color> _metadataColors(
    Map<String, dynamic> metadata,
    List<Color> fallbacks,
  ) {
    final raw = metadata['colors'];
    if (raw is! List || raw.isEmpty) return fallbacks;
    final parsed = <Color>[];
    for (int i = 0; i < raw.length; i++) {
      final fallback = i < fallbacks.length ? fallbacks[i] : fallbacks.last;
      parsed.add(_hexColor(raw[i], fallback));
    }
    while (parsed.length < fallbacks.length) {
      parsed.add(fallbacks[parsed.length]);
    }
    return parsed;
  }

  Widget _buildItemRewardPreview(
    Map<String, dynamic> item,
    AppColors colors, {
    bool large = false,
  }) {
    final imageUrl = _itemImageUrl(item);
    if (imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _buildCustomRewardPreview(
          item,
          colors,
          large: large,
        ),
      );
    }
    return _buildCustomRewardPreview(item, colors, large: large);
  }

  Widget _buildCustomRewardPreview(
    Map<String, dynamic> item,
    AppColors colors, {
    required bool large,
  }) {
    final id = (item['id'] ?? '').toString().trim().toLowerCase();
    final category = (item['category'] ?? '').toString().trim().toLowerCase();
    final metadata = _map(item['metadata']);

    return LayoutBuilder(
      builder: (context, constraints) {
        final minDim = math.min(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 160.0,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 140.0,
        );
        final compact = !large && minDim < 80;

        switch (category) {
          case 'effect':
            return _buildEffectPreview(
              id: id,
              metadata: metadata,
              large: large,
              compact: compact,
            );
          case 'font':
            return _buildFontPreview(
              id: id,
              metadata: metadata,
              large: large,
              compact: compact,
            );
          case 'frame':
            return _buildFramePreview(
              id: id,
              metadata: metadata,
              large: large,
              compact: compact,
            );
          case 'sticker':
            return _buildStickerPreview(
              id: id,
              icon: item['icon']?.toString(),
              metadata: metadata,
              large: large,
              compact: compact,
            );
          case 'theme':
          case 'design':
            return _buildThemePreview(
              id: id,
              metadata: metadata,
              large: large,
              compact: compact,
            );
          default:
            return Image.asset(
              _fallbackAssetFor(item),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            );
        }
      },
    );
  }

  Widget _buildEffectPreview({
    required String id,
    required Map<String, dynamic> metadata,
    required bool large,
    required bool compact,
  }) {
    final style = (metadata['style'] ?? '').toString().trim().toLowerCase();
    final isCloud = style == 'cloud_glow' || id.contains('cloud');
    final isSparkles = style == 'sparkles' || id.contains('sparkle');

    if (isCloud) {
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF4CA8E0),
                    Color(0xFF8CD3F5),
                    Color(0xFFD7F2FF),
                  ],
                ),
              ),
            ),
            Positioned(
              top: large ? -18 : -12,
              right: large ? -10 : -8,
              child: Container(
                width: large ? 130 : (compact ? 42 : 84),
                height: large ? 130 : (compact ? 42 : 84),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.72),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: large ? 22 : (compact ? 8 : 16),
              left: large ? -14 : -10,
              child: _softCloudShape(
                width: large ? 112 : (compact ? 38 : 74),
                opacity: 0.65,
              ),
            ),
            Positioned(
              bottom: large ? 16 : (compact ? 6 : 12),
              right: large ? -10 : -8,
              child: _softCloudShape(
                width: large ? 124 : (compact ? 40 : 80),
                opacity: 0.78,
              ),
            ),
            if (!compact)
              Center(
                child: Padding(
                  padding: EdgeInsets.only(top: large ? 12 : 16),
                  child: _miniProfileHeaderPill(
                    large: large,
                    lightSurface: true,
                    accentColor: const Color(0xFF53B5E8),
                    handle: '@kirux',
                  ),
                ),
              ),
          ],
        ),
      );
    }

    if (isSparkles) {
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF070B16),
                    Color(0xFF121A32),
                    Color(0xFF0A1122),
                  ],
                ),
              ),
            ),
            Positioned(
              top: large ? 18 : 10,
              left: large ? 38 : 18,
              child: _sparkleStar(
                size: large ? 22 : (compact ? 12 : 15),
                color: const Color(0xFFFFE58F),
              ),
            ),
            Positioned(
              top: large ? 26 : 16,
              right: large ? 42 : 16,
              child: _sparkleStar(
                size: large ? 18 : (compact ? 10 : 13),
                color: const Color(0xFF7CE8FF),
              ),
            ),
            Positioned(
              bottom: large ? 28 : 14,
              left: large ? 28 : 14,
              child: _sparkleStar(
                size: large ? 14 : (compact ? 8 : 10),
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
            Positioned(
              bottom: large ? 24 : 18,
              right: large ? 32 : 20,
              child: _sparkleStar(
                size: large ? 24 : (compact ? 12 : 16),
                color: const Color(0xFF00F0A0),
              ),
            ),
            Positioned(
              top: large ? 76 : 44,
              left: large ? 16 : 8,
              child: _sparkleDot(
                size: large ? 6 : 4,
                color: const Color(0xFFFFF3C4),
              ),
            ),
            Positioned(
              top: large ? 64 : 38,
              right: large ? 22 : 10,
              child: _sparkleDot(
                size: large ? 5 : 3.5,
                color: const Color(0xFF9BE7FF),
              ),
            ),
            if (!compact)
              Center(
                child: Padding(
                  padding: EdgeInsets.only(top: large ? 12 : 16),
                  child: _miniProfileHeaderPill(
                    large: large,
                    lightSurface: false,
                    accentColor: const Color(0xFFFFE58F),
                    handle: '@kirux',
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Default / Aurora effect (`effect_aurora`)
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF040B11),
                  Color(0xFF071B24),
                  Color(0xFF0A1024),
                ],
              ),
            ),
          ),
          Positioned(
            top: large ? -34 : -22,
            left: large ? -24 : -18,
            child: Transform.rotate(
              angle: -0.28,
              child: Container(
                width: large ? 240 : (compact ? 70 : 150),
                height: large ? 110 : (compact ? 36 : 72),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF00E68A).withValues(alpha: 0.72),
                      const Color(0xFF00D4FF).withValues(alpha: 0.48),
                      const Color(0xFF7B61FF).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: large ? -28 : -18,
            right: large ? -24 : -16,
            child: Transform.rotate(
              angle: -0.22,
              child: Container(
                width: large ? 240 : (compact ? 70 : 150),
                height: large ? 104 : (compact ? 34 : 68),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF7B61FF).withValues(alpha: 0.65),
                      const Color(0xFF00D4FF).withValues(alpha: 0.42),
                      const Color(0xFF00E68A).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!compact)
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: large ? 12 : 16),
                child: _miniProfileHeaderPill(
                  large: large,
                  lightSurface: false,
                  accentColor: const Color(0xFF00E68A),
                  handle: '@kirux',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _softCloudShape({required double width, required double opacity}) {
    final h = width * 0.42;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            right: 0,
            child: Container(
              height: h * 0.62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: opacity),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Positioned(
            left: width * 0.18,
            top: 0,
            child: Container(
              width: width * 0.42,
              height: width * 0.42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: opacity),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: width * 0.16,
            top: h * 0.12,
            child: Container(
              width: width * 0.34,
              height: width * 0.34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: opacity * 0.92),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sparkleStar({required double size, required Color color}) {
    return Container(
      width: size * 1.4,
      height: size * 1.4,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: 0.42),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Center(
        child: Text(
          '✦',
          style: TextStyle(
            color: color,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _sparkleDot({required double size, required Color color}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.8),
            blurRadius: size * 2,
          ),
        ],
      ),
    );
  }

  Widget _miniProfileHeaderPill({
    required bool large,
    required bool lightSurface,
    required Color accentColor,
    required String handle,
  }) {
    final bg = lightSurface
        ? Colors.white.withValues(alpha: 0.62)
        : const Color(0xFF0A121C).withValues(alpha: 0.68);
    final border = lightSurface
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.18);
    final textColor = lightSurface ? const Color(0xFF0E2438) : Colors.white;
    final barColor = lightSurface
        ? const Color(0xFF0E2438).withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.28);

    return Container(
      width: large ? 226 : 126,
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 9,
        vertical: large ? 11 : 8,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(large ? 18 : 14),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: lightSurface ? 0.10 : 0.34),
            blurRadius: large ? 18 : 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: large ? 38 : 26,
            height: large ? 38 : 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accentColor.withValues(alpha: 0.24),
              border: Border.all(color: accentColor, width: large ? 2 : 1.5),
            ),
            child: Center(
              child: Icon(
                Icons.person_rounded,
                size: large ? 20 : 14,
                color: textColor.withValues(alpha: 0.9),
              ),
            ),
          ),
          SizedBox(width: large ? 10 : 7),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  handle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: large ? 13 : 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                SizedBox(height: large ? 5 : 3.5),
                Container(
                  height: large ? 5 : 3.5,
                  width: large ? 86 : 48,
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFontPreview({
    required String id,
    required Map<String, dynamic> metadata,
    required bool large,
    required bool compact,
  }) {
    final fontFamily = metadata['fontFamily']?.toString().trim();
    final effectiveFamily = (fontFamily == null || fontFamily.isEmpty)
        ? (id.contains('serif') ? 'serif' : 'monospace')
        : fontFamily;
    final isSerif = effectiveFamily.toLowerCase().contains('serif');
    final accent = isSerif ? const Color(0xFFE6C280) : const Color(0xFF00E599);

    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isSerif
                ? const [Color(0xFF1D1612), Color(0xFF2B211A)]
                : const [Color(0xFF09131A), Color(0xFF102530)],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: large ? -24 : -16,
              bottom: large ? -28 : -18,
              child: Text(
                'Aa',
                style: TextStyle(
                  fontFamily: effectiveFamily,
                  color: accent.withValues(alpha: 0.08),
                  fontSize: large ? 140 : (compact ? 46 : 92),
                  fontWeight: FontWeight.w700,
                  height: 0.9,
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  large ? 22 : (compact ? 4 : 12),
                  large ? 18 : (compact ? 4 : 20),
                  large ? 22 : (compact ? 4 : 12),
                  large ? 18 : (compact ? 4 : 10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Aa',
                      style: TextStyle(
                        fontFamily: effectiveFamily,
                        color: Colors.white,
                        fontSize: large ? 54 : (compact ? 24 : 36),
                        fontWeight: isSerif ? FontWeight.w600 : FontWeight.w700,
                        letterSpacing: isSerif ? 0.5 : -1.0,
                        height: 1.0,
                      ),
                    ),
                    if (!compact) ...[
                      SizedBox(height: large ? 10 : 6),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: large ? 12 : 9,
                          vertical: large ? 5 : 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.36),
                          ),
                        ),
                        child: Text(
                          '@kirux',
                          style: TextStyle(
                            fontFamily: effectiveFamily,
                            color: accent,
                            fontSize: large ? 14 : 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    if (large) ...[
                      const SizedBox(height: 8),
                      Text(
                        isSerif
                            ? 'Estilo clásico y editorial'
                            : 'Tipografía técnica 01',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: effectiveFamily,
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFramePreview({
    required String id,
    required Map<String, dynamic> metadata,
    required bool large,
    required bool compact,
  }) {
    final style = (metadata['style'] ?? '').toString().trim().toLowerCase();
    final isGlass = style == 'glass' || id.contains('crystal');
    final isOrbit = style == 'orbit' || id.contains('orbit');

    final defaultPalette = isGlass
        ? const [Color(0xFFB7E6F7), Color(0xFF79C9E8)]
        : isOrbit
            ? const [Color(0xFF00F5B8), Color(0xFF13A5FF)]
            : const [Color(0xFF00D878), Color(0xFF007F48)];
    final palette = _metadataColors(metadata, defaultPalette);
    final primary = palette[0];
    final secondary = palette.length > 1 ? palette[1] : palette[0];

    final stageColors = isGlass
        ? const [Color(0xFF0E2334), Color(0xFF1C415C)]
        : isOrbit
            ? const [Color(0xFF050E1D), Color(0xFF0D233D)]
            : const [Color(0xFF051810), Color(0xFF0B2F20)];

    final outerSize = large ? 108.0 : (compact ? 42.0 : 72.0);
    final ringWidth = large ? 6.5 : (compact ? 3.2 : 4.8);

    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [stageColors[1], stageColors[0]],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: compact ? 0 : (large ? 6 : 12)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: outerSize + (isOrbit ? (large ? 22 : 14) : 0),
                      height: outerSize + (isOrbit ? (large ? 22 : 14) : 0),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (isOrbit)
                            Transform.rotate(
                              angle: -0.45,
                              child: Container(
                                width: outerSize + (large ? 18 : 10),
                                height: outerSize * 0.62,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: secondary.withValues(alpha: 0.45),
                                    width: large ? 1.8 : 1.2,
                                  ),
                                ),
                              ),
                            ),
                          Container(
                            width: outerSize,
                            height: outerSize,
                            padding: EdgeInsets.all(ringWidth),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SweepGradient(
                                startAngle: 0,
                                endAngle: math.pi * 2,
                                colors: isGlass
                                    ? [
                                        primary,
                                        Colors.white.withValues(alpha: 0.95),
                                        secondary,
                                        primary.withValues(alpha: 0.78),
                                        primary,
                                      ]
                                    : [
                                        primary,
                                        secondary,
                                        primary,
                                      ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(
                                    alpha: isGlass ? 0.48 : 0.62,
                                  ),
                                  blurRadius: large ? 24 : 14,
                                  spreadRadius: large ? 2 : 0.5,
                                ),
                                BoxShadow(
                                  color: secondary.withValues(alpha: 0.36),
                                  blurRadius: large ? 14 : 8,
                                ),
                              ],
                            ),
                            child: Container(
                              padding: EdgeInsets.all(large ? 3.5 : 2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF0A1219),
                              ),
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF213142),
                                      Color(0xFF101924),
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: outerSize * 0.46,
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (isGlass)
                            Positioned(
                              top: outerSize * 0.08,
                              left: outerSize * 0.18,
                              child: Container(
                                width: large ? 12 : (compact ? 5 : 8),
                                height: large ? 12 : (compact ? 5 : 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.white.withValues(alpha: 0.8),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (isOrbit)
                            Positioned(
                              top: large ? 6 : 2,
                              right: large ? 10 : 4,
                              child: Container(
                                width: large ? 12 : (compact ? 5 : 8),
                                height: large ? 12 : (compact ? 5 : 8),
                                decoration: BoxDecoration(
                                  color: primary,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: primary.withValues(alpha: 0.95),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (large) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Text(
                          '@kirux',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickerPreview({
    required String id,
    required String? icon,
    required Map<String, dynamic> metadata,
    required bool large,
    required bool compact,
  }) {
    final emoji = (metadata['emoji'] ?? icon ?? '✦').toString().trim();
    final isDiamond = emoji.contains('💎') || id.contains('diamond');
    final isLeaf = emoji.contains('🍃') || id.contains('leaf');

    final stageColors = isDiamond
        ? const [Color(0xFF0A1D33), Color(0xFF153E66)]
        : isLeaf
            ? const [Color(0xFF071F14), Color(0xFF0F3D27)]
            : const [Color(0xFF211708), Color(0xFF3E2B0D)];
    final glowColor = isDiamond
        ? const Color(0xFF56CCF2)
        : isLeaf
            ? const Color(0xFF00E68A)
            : const Color(0xFFFFD15C);

    if (compact) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: stageColors,
          ),
        ),
        child: Center(
          child: Text(
            emoji.isEmpty ? '✦' : emoji,
            style: const TextStyle(fontSize: 28),
          ),
        ),
      );
    }

    final cardWidth = large ? 228.0 : 122.0;
    final cardHeight = large ? 104.0 : 66.0;
    final badgeSize = large ? 62.0 : 42.0;

    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: stageColors,
          ),
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: large ? 8 : 16),
            child: SizedBox(
              width: cardWidth + (large ? 20 : 12),
              height: cardHeight + (large ? 20 : 12),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: cardWidth,
                    height: cardHeight,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E1722),
                      borderRadius: BorderRadius.circular(large ? 18 : 13),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.38),
                          blurRadius: large ? 18 : 10,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: large ? 32 : 20,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                glowColor.withValues(alpha: 0.52),
                                glowColor.withValues(alpha: 0.14),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: large ? 12 : 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: large ? 34 : 22,
                                  height: large ? 34 : 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.12),
                                    border: Border.all(
                                      color: glowColor.withValues(alpha: 0.65),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: large ? 18 : 12,
                                      color: Colors.white.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                                SizedBox(width: large ? 10 : 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: large ? 7 : 5,
                                        width: large ? 76 : 44,
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.82),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      SizedBox(height: large ? 6 : 4),
                                      Container(
                                        height: large ? 5 : 3.5,
                                        width: large ? 52 : 30,
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.28),
                                          borderRadius:
                                              BorderRadius.circular(999),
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
                  Positioned(
                    top: large ? -4 : -2,
                    right: large ? -2 : 0,
                    child: Transform.rotate(
                      angle: 0.16,
                      child: Container(
                        width: badgeSize,
                        height: badgeSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white,
                              Color(0xFFEAF3FA),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white,
                            width: large ? 3 : 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: glowColor.withValues(alpha: 0.5),
                              blurRadius: large ? 16 : 10,
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            emoji.isEmpty ? '✦' : emoji,
                            style: TextStyle(fontSize: large ? 31 : 21),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemePreview({
    required String id,
    required Map<String, dynamic> metadata,
    required bool large,
    required bool compact,
  }) {
    final style = (metadata['style'] ?? '').toString().trim().toLowerCase();
    final isWin98 = style == 'windows98' || id.contains('windows98');
    final isSkyGlass = style == 'sky_glass' || id.contains('sky_glass');
    final isNeon = style == 'neon' || id.contains('neon');

    if (isWin98) {
      final palette = _metadataColors(
        metadata,
        const [Color(0xFFC0C0C0), Color(0xFF0B2861)],
      );
      final grey = palette[0];
      final navy = palette[1];
      return _buildWindows98Preview(
        grey: grey,
        navy: navy,
        large: large,
        compact: compact,
      );
    }

    if (isSkyGlass) {
      final palette = _metadataColors(
        metadata,
        const [Color(0xFFB7E6F7), Color(0xFF75C9E9), Color(0xFFECFAFF)],
      );
      return _buildSkyGlassPreview(
        palette: palette,
        large: large,
        compact: compact,
      );
    }

    final palette = _metadataColors(
      metadata,
      isNeon
          ? const [Color(0xFF07111C), Color(0xFF08DCA0), Color(0xFF6F63FF)]
          : const [Color(0xFF0F172A), Color(0xFF00D878), Color(0xFF38BDF8)],
    );
    return _buildNeonNightPreview(
      palette: palette,
      large: large,
      compact: compact,
    );
  }

  Widget _buildWindows98Preview({
    required Color grey,
    required Color navy,
    required bool large,
    required bool compact,
  }) {
    final winWidth = large ? 248.0 : (compact ? 48.0 : 132.0);
    final winHeight = large ? 132.0 : (compact ? 38.0 : 78.0);

    return ClipRect(
      child: Container(
        color: const Color(0xFF008080),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: compact ? 0 : (large ? 4 : 16)),
            child: Container(
              width: winWidth,
              height: winHeight,
              decoration: BoxDecoration(
                color: grey,
                border: const Border(
                  top: BorderSide(color: Colors.white, width: 2),
                  left: BorderSide(color: Colors.white, width: 2),
                  right: BorderSide(color: Color(0xFF404040), width: 2),
                  bottom: BorderSide(color: Color(0xFF404040), width: 2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 0,
                    offset: const Offset(2, 2),
                  ),
                ],
              ),
              padding: EdgeInsets.all(compact ? 1.5 : 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: large ? 22 : (compact ? 10 : 15),
                    padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 5),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [navy, const Color(0xFF1084D0)],
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            compact ? '98' : 'Kirux.exe',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: large ? 10.5 : (compact ? 6.5 : 8),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                        Container(
                          width: large ? 15 : (compact ? 7 : 11),
                          height: large ? 14 : (compact ? 7 : 10),
                          decoration: BoxDecoration(
                            color: grey,
                            border: const Border(
                              top: BorderSide(color: Colors.white, width: 1),
                              left: BorderSide(color: Colors.white, width: 1),
                              right: BorderSide(
                                color: Color(0xFF404040),
                                width: 1,
                              ),
                              bottom: BorderSide(
                                color: Color(0xFF404040),
                                width: 1,
                              ),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '×',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: large ? 11 : (compact ? 6 : 8),
                                fontWeight: FontWeight.w900,
                                height: 0.9,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!compact)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(large ? 10 : 6),
                        child: Row(
                          children: [
                            Container(
                              width: large ? 42 : 24,
                              height: large ? 42 : 24,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  top: BorderSide(
                                    color: Color(0xFF808080),
                                    width: 1.5,
                                  ),
                                  left: BorderSide(
                                    color: Color(0xFF808080),
                                    width: 1.5,
                                  ),
                                  right: BorderSide(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                  bottom: BorderSide(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  Icons.person_rounded,
                                  size: large ? 24 : 14,
                                  color: navy,
                                ),
                              ),
                            ),
                            SizedBox(width: large ? 10 : 6),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: large ? 8 : 5,
                                    width: large ? 96 : 52,
                                    color: const Color(0xFF1F1F1F),
                                  ),
                                  SizedBox(height: large ? 6 : 4),
                                  Container(
                                    height: large ? 6 : 4,
                                    width: large ? 68 : 38,
                                    color: const Color(0xFF6B6B6B),
                                  ),
                                  if (large) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: grey,
                                        border: const Border(
                                          top: BorderSide(
                                            color: Colors.white,
                                            width: 1.2,
                                          ),
                                          left: BorderSide(
                                            color: Colors.white,
                                            width: 1.2,
                                          ),
                                          right: BorderSide(
                                            color: Color(0xFF404040),
                                            width: 1.2,
                                          ),
                                          bottom: BorderSide(
                                            color: Color(0xFF404040),
                                            width: 1.2,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'OK',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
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
          ),
        ),
      ),
    );
  }

  Widget _buildSkyGlassPreview({
    required List<Color> palette,
    required bool large,
    required bool compact,
  }) {
    final c0 = palette[0];
    final c1 = palette.length > 1 ? palette[1] : palette[0];
    final c2 = palette.length > 2 ? palette[2] : const Color(0xFFECFAFF);
    final cardWidth = large ? 242.0 : 128.0;
    final cardHeight = large ? 124.0 : 74.0;

    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c1, c0, c2],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: large ? 10 : 6,
              left: large ? -12 : -10,
              child: _softCloudShape(
                width: large ? 110 : (compact ? 36 : 68),
                opacity: 0.72,
              ),
            ),
            Positioned(
              bottom: large ? 8 : 4,
              right: large ? -10 : -8,
              child: _softCloudShape(
                width: large ? 122 : (compact ? 38 : 74),
                opacity: 0.82,
              ),
            ),
            if (!compact)
              Center(
                child: Padding(
                  padding: EdgeInsets.only(top: large ? 4 : 16),
                  child: Container(
                    width: cardWidth,
                    height: cardHeight,
                    decoration: BoxDecoration(
                      color: c2.withValues(alpha: 0.74),
                      borderRadius: BorderRadius.circular(large ? 20 : 14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF287FA6).withValues(alpha: 0.2),
                          blurRadius: large ? 20 : 10,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: large ? 34 : 20,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                c1.withValues(alpha: 0.78),
                                c0.withValues(alpha: 0.55),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: large ? 14 : 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: large ? 40 : 24,
                                  height: large ? 40 : 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                    border: Border.all(
                                      color: c1,
                                      width: large ? 2.2 : 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: large ? 20 : 13,
                                      color: const Color(0xFF256D91),
                                    ),
                                  ),
                                ),
                                SizedBox(width: large ? 10 : 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: large ? 8 : 5,
                                        width: large ? 88 : 48,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF15435E)
                                              .withValues(alpha: 0.8),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      SizedBox(height: large ? 6 : 4),
                                      Container(
                                        height: large ? 5.5 : 3.5,
                                        width: large ? 60 : 34,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF15435E)
                                              .withValues(alpha: 0.28),
                                          borderRadius:
                                              BorderRadius.circular(999),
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
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNeonNightPreview({
    required List<Color> palette,
    required bool large,
    required bool compact,
  }) {
    final bg = palette[0];
    final neonA = palette.length > 1 ? palette[1] : const Color(0xFF08DCA0);
    final neonB = palette.length > 2 ? palette[2] : const Color(0xFF6F63FF);
    final cardWidth = large ? 242.0 : 128.0;
    final cardHeight = large ? 124.0 : 74.0;

    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              bg,
              Color.lerp(bg, neonB, 0.22) ?? bg,
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -18,
              left: -14,
              child: Container(
                width: large ? 120 : 68,
                height: large ? 120 : 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      neonA.withValues(alpha: 0.38),
                      neonA.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -20,
              right: -14,
              child: Container(
                width: large ? 130 : 74,
                height: large ? 130 : 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      neonB.withValues(alpha: 0.44),
                      neonB.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            if (!compact)
              Center(
                child: Padding(
                  padding: EdgeInsets.only(top: large ? 4 : 16),
                  child: Container(
                    width: cardWidth,
                    height: cardHeight,
                    decoration: BoxDecoration(
                      color: bg.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(large ? 20 : 14),
                      border: Border.all(
                        color: neonA.withValues(alpha: 0.52),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: neonA.withValues(alpha: 0.2),
                          blurRadius: large ? 20 : 10,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: large ? 34 : 20,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [neonA, neonB],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: large ? 14 : 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: large ? 40 : 24,
                                  height: large ? 40 : 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFF0E1B2B),
                                    border: Border.all(
                                      color: neonA,
                                      width: large ? 2.2 : 1.6,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: large ? 20 : 13,
                                      color: Colors.white.withValues(alpha: 0.9),
                                    ),
                                  ),
                                ),
                                SizedBox(width: large ? 10 : 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: large ? 8 : 5,
                                        width: large ? 84 : 46,
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.9),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      SizedBox(height: large ? 7 : 4.5),
                                      Row(
                                        children: [
                                          Container(
                                            height: large ? 6 : 4,
                                            width: large ? 38 : 22,
                                            decoration: BoxDecoration(
                                              color: neonA,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Container(
                                            height: large ? 6 : 4,
                                            width: large ? 30 : 18,
                                            decoration: BoxDecoration(
                                              color: neonB,
                                              borderRadius:
                                                  BorderRadius.circular(999),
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
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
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
                  _buildItemRewardPreview(item, colors),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.35, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.22),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.16),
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
                      _buildItemRewardPreview(item, colors, large: true),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              colors.card.withValues(alpha: 0.94),
                            ],
                            stops: const [0.72, 1.0],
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
                      child: _buildItemRewardPreview(item, colors),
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
