import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:kirux/src/widgets/common/liquid_glass.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../services/theme/seasonal_service.dart';
import '../../services/theme/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const int _totalSteps = 4;

  final PageController _pageCtrl = PageController();
  late final AnimationController _introCtrl;
  int _currentStep = 0;
  bool _isSaving = false;

  final _fullNameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  XFile? _avatarFile;
  Uint8List? _avatarBytes;
  XFile? _bannerFile;
  Uint8List? _bannerBytes;

  bool _seasonalParticles = SeasonalService.isEnabled;
  String _selectedThemeKey = kThemeLight;

  bool _notifLikes = true;
  bool _notifComments = true;
  bool _notifFollows = true;
  bool _notifDms = true;
  bool _notifMentions = true;

  bool _enable2FA = false;
  final _pinCtrl = TextEditingController();
  List<String> _backupCodes = [];
  bool _codesDownloadedOrCopied = false;

  List<UserModel> _suggested = [];
  final Set<String> _followed = {};
  bool _isLoadingSuggested = true;
  bool _isFollowingAll = false;

  static const _themeOptions = <_ThemeOption>[
    _ThemeOption(
      key: kThemeLight,
      label: 'Claro',
      subtitle: 'Minimalista',
      accent: Color(0xFF10D466),
      surface: Color(0xFFFFFFFF),
      isLightPreview: true,
    ),
    _ThemeOption(
      key: kThemeDark,
      label: 'Oscuro',
      subtitle: 'OLED puro',
      accent: Color(0xFF10D466),
      surface: Color(0xFF0A0C0F),
    ),
    _ThemeOption(
      key: kThemeMidnight,
      label: 'Midnight',
      subtitle: 'Índigo suave',
      accent: Color(0xFF38BDF8),
      surface: Color(0xFF0B1020),
    ),
    _ThemeOption(
      key: kThemeAurora,
      label: 'Aurora',
      subtitle: 'Turquesa',
      accent: Color(0xFF14B8A6),
      surface: Color(0xFF0B181C),
    ),
    _ThemeOption(
      key: kThemeSunset,
      label: 'Sunset',
      subtitle: 'Cálido',
      accent: Color(0xFFFF6B4A),
      surface: Color(0xFF161018),
    ),
    _ThemeOption(
      key: kThemeNebula,
      label: 'Nebula',
      subtitle: 'Violeta',
      accent: Color(0xFFA855F7),
      surface: Color(0xFF110E1C),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 580),
    )..forward();
    _selectedThemeKey =
        Provider.of<ThemeProvider>(context, listen: false).themeKey;
    _loadInitialUserData();
    _loadSuggested();
    _backupCodes = ApiService.generateBackupCodes();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _introCtrl.dispose();
    _fullNameCtrl.dispose();
    _bioCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _loadInitialUserData() {
    final auth = Provider.of<AuthService>(context, listen: false);
    final u = auth.user;
    if (u != null) {
      _fullNameCtrl.text =
          u['full_name']?.toString() ?? u['username']?.toString() ?? '';
      _bioCtrl.text = u['bio']?.toString() ?? '';
    }
  }

  Future<void> _loadSuggested() async {
    try {
      final users = await ApiService.getSuggestedUsers();
      if (mounted) {
        setState(() {
          _suggested = users;
          _isLoadingSuggested = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingSuggested = false);
      }
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final p = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
      );
      if (p != null) {
        final bytes = await p.readAsBytes();
        if (mounted) {
          setState(() {
            _avatarFile = p;
            _avatarBytes = bytes;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _pickBanner() async {
    try {
      final p = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (p != null) {
        final bytes = await p.readAsBytes();
        if (mounted) {
          setState(() {
            _bannerFile = p;
            _bannerBytes = bytes;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _toggleFollow(UserModel user) async {
    HapticFeedback.selectionClick();
    try {
      await ApiService.toggleFollow(user.id);
      if (mounted) {
        setState(() {
          if (_followed.contains(user.id)) {
            _followed.remove(user.id);
          } else {
            _followed.add(user.id);
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _followAll() async {
    HapticFeedback.lightImpact();
    setState(() => _isFollowingAll = true);
    for (final u in _suggested) {
      if (!_followed.contains(u.id)) {
        try {
          await ApiService.toggleFollow(u.id);
          if (mounted) setState(() => _followed.add(u.id));
        } catch (_) {}
      }
    }
    if (mounted) setState(() => _isFollowingAll = false);
  }

  Future<void> _copyOrShareCodes() async {
    final text = "=== CÓDIGOS DE RECUPERACIÓN DE KIRUX ===\n\n"
        "Guarda estos códigos en un lugar seguro. Cada uno puede usarse una vez para acceder a tu cuenta si pierdes tu PIN o dispositivo:\n\n"
        "${_backupCodes.map((c) => '• $c').join('\n')}\n\n"
        "Generados el: ${DateTime.now().toIso8601String()}";

    await Clipboard.setData(ClipboardData(text: text));
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Códigos de Recuperación Kirux'),
      );
    } catch (_) {}

    if (mounted) {
      setState(() => _codesDownloadedOrCopied = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Códigos copiados y guardados'),
          backgroundColor: AppColors.of(context).primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _finishSetup() async {
    if (_isSaving) return;
    HapticFeedback.lightImpact();
    setState(() => _isSaving = true);

    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final uid = auth.currentUserId;

      if (uid != null) {
        String? avatarUrl;
        String? bannerUrl;

        if (_avatarFile != null) {
          avatarUrl = await ApiService.uploadAvatar(
            _avatarFile!,
            throwOnError: true,
          );
        }
        if (_bannerFile != null) {
          bannerUrl = await ApiService.uploadBanner(
            _bannerFile!,
            throwOnError: true,
          );
        }

        final updates = <String, dynamic>{
          if (_fullNameCtrl.text.trim().isNotEmpty)
            'full_name': _fullNameCtrl.text.trim(),
          if (_bioCtrl.text.trim().isNotEmpty) 'bio': _bioCtrl.text.trim(),
          if (avatarUrl != null && avatarUrl.isNotEmpty)
            'avatar_url': avatarUrl,
          if (bannerUrl != null && bannerUrl.isNotEmpty)
            'banner_url': bannerUrl,
          'notif_likes': _notifLikes,
          'notif_comments': _notifComments,
          'notif_follows': _notifFollows,
          'notif_dms': _notifDms,
          'notif_mentions': _notifMentions,
          'notif_updates': true,
          'onboarding_completed': true,
        };

        if (_enable2FA && _pinCtrl.text.trim().isNotEmpty) {
          updates['two_factor_enabled'] = true;
          updates['two_factor_pin'] = _pinCtrl.text.trim();
          updates['backup_codes'] = _backupCodes;
        }

        await ApiService.updateUserSettings(updates);
        await SeasonalService.setEnabled(_seasonalParticles);
        await auth.refreshProfile();
      }

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('Error saving onboarding: $e');
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _nextStep() {
    HapticFeedback.lightImpact();
    if (_currentStep < _totalSteps - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishSetup();
    }
  }

  void _prevStep() {
    HapticFeedback.selectionClick();
    if (_currentStep > 0) {
      _pageCtrl.previousPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final slideIn = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutCubic));

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _introCtrl, curve: Curves.easeOut),
          child: SlideTransition(
            position: slideIn,
            child: Column(
              children: [
                _buildTopBar(colors),
                Expanded(
                  child: PageView(
                    controller: _pageCtrl,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: (idx) => setState(() => _currentStep = idx),
                    children: [
                      _AnimatedStep(
                        controller: _pageCtrl,
                        index: 0,
                        child: _buildStep1Profile(colors),
                      ),
                      _AnimatedStep(
                        controller: _pageCtrl,
                        index: 1,
                        child: _buildStep2Visuals(colors, themeProvider),
                      ),
                      _AnimatedStep(
                        controller: _pageCtrl,
                        index: 2,
                        child: _buildStep3Notifications(colors),
                      ),
                      _AnimatedStep(
                        controller: _pageCtrl,
                        index: 3,
                        child: _buildStep4SecurityAndFollows(colors),
                      ),
                    ],
                  ),
                ),
                _buildBottomDock(colors),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _currentStep > 0 ? 1 : 0,
              child: IgnorePointer(
                ignoring: _currentStep == 0,
                child: GestureDetector(
                  onTap: _prevStep,
                  child: LiquidGlassSurface(
                    borderRadius: 999,
                    useNativeGlass: false,
                    child: Center(
                      child: AdaptiveIcon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: colors.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: List.generate(_totalSteps, (index) {
                  final active = index <= _currentStep;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      height: 3.5,
                      margin: EdgeInsets.only(
                        right: index == _totalSteps - 1 ? 0 : 6,
                      ),
                      decoration: BoxDecoration(
                        color: active ? colors.primary : colors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          TextButton(
            onPressed: _isSaving ? null : _finishSetup,
            style: TextButton.styleFrom(
              foregroundColor: colors.subtext,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(48, 36),
            ),
            child: const Text(
              'Omitir',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomDock(AppColors colors) {
    final isLast = _currentStep == _totalSteps - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          onPressed: _isSaving ? null : _nextStep,
          style: FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _isSaving
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: colors.onPrimary,
                    strokeWidth: 2,
                  ),
                )
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Row(
                    key: ValueKey(isLast),
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isLast ? 'Empezar en Kirux' : 'Continuar',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 6),
                      AdaptiveIcon(
                        isLast
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 18,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _stepHeader(
    AppColors colors, {
    required int stepIndex,
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PASO ${stepIndex + 1} DE $_totalSteps',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: colors.primary,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: colors.text,
            letterSpacing: -0.8,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14.5,
            color: colors.subtext,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration(AppColors colors, String hint) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.7)),
        filled: true,
        fillColor: colors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );

  Widget _buildStep1Profile(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _stepHeader(
          colors,
          stepIndex: 0,
          title: 'Tu perfil',
          subtitle: 'Personaliza cómo te verán los demás en la comunidad.',
        ),
        const SizedBox(height: 24),
        LiquidGlassSurface(
          borderRadius: 24,
          useNativeGlass: false,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  GestureDetector(
                    onTap: _pickBanner,
                    child: Container(
                      height: 132,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: colors.cardElevated,
                        image: _bannerBytes != null
                            ? DecorationImage(
                                image: MemoryImage(_bannerBytes!),
                                fit: BoxFit.cover,
                              )
                            : null,
                        gradient: _bannerBytes == null
                            ? LinearGradient(
                                colors: [
                                  colors.primary.withValues(alpha: 0.22),
                                  colors.cardElevated,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                      ),
                      alignment: Alignment.topRight,
                      padding: const EdgeInsets.all(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AdaptiveIcon(
                              Icons.photo_camera_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Portada',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -36,
                    child: GestureDetector(
                      onTap: _pickAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: colors.border),
                            ),
                            child: CircleAvatar(
                              radius: 38,
                              backgroundColor: colors.cardElevated,
                              backgroundImage: _avatarBytes != null
                                  ? MemoryImage(_avatarBytes!)
                                  : null,
                              child: _avatarBytes == null
                                  ? AdaptiveIcon(
                                      Icons.person_rounded,
                                      size: 36,
                                      color: colors.subtext,
                                    )
                                  : null,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: 0,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.surface,
                                  width: 2,
                                ),
                              ),
                              child: AdaptiveIcon(
                                Icons.add_a_photo_rounded,
                                size: 12,
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 44),
              Text(
                _fullNameCtrl.text.trim().isEmpty
                    ? 'Tu nombre'
                    : _fullNameCtrl.text.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Toca la foto o portada para cambiarlas',
                style: TextStyle(color: colors.subtext, fontSize: 12),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _fullNameCtrl,
          onChanged: (_) => setState(() {}),
          style: TextStyle(
            color: colors.text,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
          decoration: _fieldDecoration(colors, 'Nombre visible'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bioCtrl,
          maxLines: 3,
          style: TextStyle(color: colors.text, fontSize: 14.5),
          decoration: _fieldDecoration(colors, 'Cuéntanos algo sobre ti...'),
        ),
      ],
    );
  }

  Widget _buildStep2Visuals(AppColors colors, ThemeProvider themeProvider) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _stepHeader(
          colors,
          stepIndex: 1,
          title: 'Apariencia',
          subtitle: 'Elige el estilo visual que mejor se adapte a ti.',
        ),
        const SizedBox(height: 22),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _themeOptions.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.65,
          ),
          itemBuilder: (context, index) {
            final option = _themeOptions[index];
            final selected = _selectedThemeKey == option.key;
            return _buildThemeTile(option, selected, colors, themeProvider);
          },
        ),
        const SizedBox(height: 18),
        LiquidGlassSurface(
          borderRadius: 18,
          useNativeGlass: false,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AdaptiveIcon(
                  Icons.auto_awesome_rounded,
                  color: colors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Efectos de temporada',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      'Partículas ambientales sutiles',
                      style: TextStyle(fontSize: 12.5, color: colors.subtext),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _seasonalParticles,
                activeTrackColor: colors.primary,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _seasonalParticles = v);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThemeTile(
    _ThemeOption option,
    bool selected,
    AppColors colors,
    ThemeProvider themeProvider,
  ) {
    final textOnTile =
        option.isLightPreview ? const Color(0xFF0F1419) : Colors.white;
    final subtextOnTile = option.isLightPreview
        ? const Color(0xFF536471)
        : Colors.white.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedThemeKey = option.key);
        themeProvider.setTheme(option.key);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: option.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? option.accent
                : (option.isLightPreview
                    ? const Color(0x180F1419)
                    : Colors.white.withValues(alpha: 0.10)),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: option.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const Spacer(),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: selected ? 1 : 0,
                  child: AdaptiveIcon(
                    Icons.check_circle_rounded,
                    color: option.accent,
                    size: 18,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.label,
                  style: TextStyle(
                    color: textOnTile,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  option.subtitle,
                  style: TextStyle(
                    color: subtextOnTile,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep3Notifications(AppColors colors) {
    final items = <_NotifItem>[
      _NotifItem(
        title: 'Me gusta',
        subtitle: 'Cuando alguien reacciona a tus posts',
        icon: Icons.favorite_rounded,
        color: const Color(0xFFEF4444),
        value: _notifLikes,
        onChanged: (v) => setState(() => _notifLikes = v),
      ),
      _NotifItem(
        title: 'Comentarios',
        subtitle: 'Respuestas en tus publicaciones',
        icon: Icons.chat_bubble_rounded,
        color: const Color(0xFF3B82F6),
        value: _notifComments,
        onChanged: (v) => setState(() => _notifComments = v),
      ),
      _NotifItem(
        title: 'Mensajes directos',
        subtitle: 'Nuevos mensajes y grupos',
        icon: Icons.mail_rounded,
        color: const Color(0xFF10B981),
        value: _notifDms,
        onChanged: (v) => setState(() => _notifDms = v),
      ),
      _NotifItem(
        title: 'Nuevos seguidores',
        subtitle: 'Cuando alguien empieza a seguirte',
        icon: Icons.person_add_rounded,
        color: const Color(0xFF8B5CF6),
        value: _notifFollows,
        onChanged: (v) => setState(() => _notifFollows = v),
      ),
      _NotifItem(
        title: 'Menciones',
        subtitle: 'Cuando te etiquetan con @usuario',
        icon: Icons.alternate_email_rounded,
        color: const Color(0xFFF59E0B),
        value: _notifMentions,
        onChanged: (v) => setState(() => _notifMentions = v),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _stepHeader(
          colors,
          stepIndex: 2,
          title: 'Notificaciones',
          subtitle: 'Recibe solo los avisos que realmente te importan.',
        ),
        const SizedBox(height: 22),
        LiquidGlassSurface(
          borderRadius: 20,
          useNativeGlass: false,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                _buildNotifRow(items[i], colors),
                if (i < items.length - 1)
                  Divider(
                    height: 1,
                    indent: 62,
                    endIndent: 16,
                    color: colors.divider,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotifRow(_NotifItem item, AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AdaptiveIcon(item.icon, color: item.color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                Text(
                  item.subtitle,
                  style: TextStyle(fontSize: 12.5, color: colors.subtext),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: item.value,
            activeTrackColor: colors.primary,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              item.onChanged(v);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStep4SecurityAndFollows(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _stepHeader(
          colors,
          stepIndex: 3,
          title: 'Seguridad y red',
          subtitle: 'Protege tu cuenta y conecta con personas de Kirux.',
        ),
        const SizedBox(height: 22),
        LiquidGlassSurface(
          borderRadius: 20,
          useNativeGlass: false,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: AdaptiveIcon(
                      Icons.verified_user_rounded,
                      color: colors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verificación en dos pasos',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: colors.text,
                          ),
                        ),
                        Text(
                          'Añade un PIN de 6 dígitos opcional',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colors.subtext,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _enable2FA,
                    activeTrackColor: colors.primary,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _enable2FA = v);
                    },
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: _enable2FA
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 14),
                          TextField(
                            controller: _pinCtrl,
                            keyboardType: TextInputType.number,
                            obscureText: true,
                            maxLength: 6,
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 18,
                              letterSpacing: 6,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _fieldDecoration(
                              colors,
                              'PIN de 6 dígitos',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _backupCodes
                                .take(6)
                                .map(
                                  (code) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.cardElevated,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Text(
                                      code,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.text,
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: _copyOrShareCodes,
                            style: TextButton.styleFrom(
                              foregroundColor: colors.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                            ),
                            icon: AdaptiveIcon(
                              _codesDownloadedOrCopied
                                  ? Icons.check_circle_rounded
                                  : Icons.download_rounded,
                              size: 18,
                              color: colors.primary,
                            ),
                            label: Text(
                              _codesDownloadedOrCopied
                                  ? 'Códigos guardados'
                                  : 'Guardar códigos de recuperación',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'Sugerencias para seguir',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: colors.text,
                letterSpacing: -0.2,
              ),
            ),
            const Spacer(),
            if (_suggested.isNotEmpty)
              TextButton(
                onPressed: _isFollowingAll ? null : _followAll,
                style: TextButton.styleFrom(
                  foregroundColor: colors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text(
                  'Seguir a todos',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isLoadingSuggested)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(
                color: colors.primary,
                strokeWidth: 2,
              ),
            ),
          )
        else if (_suggested.isNotEmpty)
          LiquidGlassSurface(
            borderRadius: 20,
            useNativeGlass: false,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (int i = 0; i < _suggested.take(5).length; i++) ...[
                  _buildSuggestedRow(_suggested[i], colors),
                  if (i < _suggested.take(5).length - 1)
                    Divider(
                      height: 1,
                      indent: 64,
                      endIndent: 14,
                      color: colors.divider,
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSuggestedRow(UserModel user, AppColors colors) {
    final isFollowed = _followed.contains(user.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: colors.cardElevated,
            backgroundImage: user.avatarUrl.isNotEmpty
                ? NetworkImage(user.avatarUrl)
                : null,
            child: user.avatarUrl.isEmpty
                ? Text(
                    user.username.isNotEmpty
                        ? user.username[0].toUpperCase()
                        : 'K',
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: colors.text,
                  ),
                ),
                Text(
                  '@${user.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.subtext, fontSize: 12.5),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => _toggleFollow(user),
            style: FilledButton.styleFrom(
              backgroundColor: isFollowed
                  ? colors.primary.withValues(alpha: 0.14)
                  : colors.primary,
              foregroundColor:
                  isFollowed ? colors.primary : colors.onPrimary,
              elevation: 0,
              minimumSize: const Size(82, 34),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
            ),
            child: Text(
              isFollowed ? 'Siguiendo' : 'Seguir',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption {
  final String key;
  final String label;
  final String subtitle;
  final Color accent;
  final Color surface;
  final bool isLightPreview;

  const _ThemeOption({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.accent,
    required this.surface,
    this.isLightPreview = false,
  });
}

class _NotifItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _NotifItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.value,
    required this.onChanged,
  });
}

class _AnimatedStep extends StatelessWidget {
  const _AnimatedStep({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        double page = index.toDouble();
        if (controller.hasClients && controller.position.hasContentDimensions) {
          page = controller.page ?? index.toDouble();
        }
        final delta = (page - index).clamp(-1.0, 1.0);
        final distance = delta.abs();
        final opacity = (1 - distance * 1.15).clamp(0.0, 1.0);
        final scale = 1 - distance * 0.04;
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(delta * 28, 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}
