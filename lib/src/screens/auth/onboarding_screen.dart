import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../services/theme/theme_provider.dart';
import '../../services/theme/seasonal_service.dart';
import '../../models/user/user_model.dart';
import '../../theme/app_theme.dart';
import '../home/home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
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
  String _selectedThemeKey = 'dark';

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

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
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
    final users = await ApiService.getSuggestedUsers();
    if (mounted) {
      setState(() {
        _suggested = users;
        _isLoadingSuggested = false;
      });
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final p = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 85, maxWidth: 800);
      if (p != null) {
        final bytes = await p.readAsBytes();
        setState(() {
          _avatarFile = p;
          _avatarBytes = bytes;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickBanner() async {
    try {
      final p = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200);
      if (p != null) {
        final bytes = await p.readAsBytes();
        setState(() {
          _bannerFile = p;
          _bannerBytes = bytes;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleFollow(UserModel user) async {
    try {
      await ApiService.toggleFollow(user.id);
      setState(() {
        if (_followed.contains(user.id)) {
          _followed.remove(user.id);
        } else {
          _followed.add(user.id);
        }
      });
    } catch (_) {}
  }

  Future<void> _followAll() async {
    setState(() => _isFollowingAll = true);
    for (final u in _suggested) {
      if (!_followed.contains(u.id)) {
        try {
          await ApiService.toggleFollow(u.id);
          setState(() => _followed.add(u.id));
        } catch (_) {}
      }
    }
    setState(() => _isFollowingAll = false);
  }

  Future<void> _copyOrShareCodes() async {
    final text = "=== CÓDIGOS DE RECUPERACIÓN DE KIRUX ===\n\n"
        "Guarda estos códigos en un lugar seguro. Cada uno puede usarse una vez para acceder a tu cuenta si pierdes tu PIN o dispositivo:\n\n"
        "${_backupCodes.map((c) => '• $c').join('\n')}\n\n"
        "Generados el: ${DateTime.now().toIso8601String()}";

    await Clipboard.setData(ClipboardData(text: text));
    try {
      await SharePlus.instance.share(
          ShareParams(text: text, subject: 'Códigos de Recuperación Kirux'));
    } catch (_) {}

    setState(() => _codesDownloadedOrCopied = true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Códigos copiados y guardados con éxito 📋'),
          backgroundColor: Color(0xFF00C853),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _finishSetup() async {
    if (_isSaving) return;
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
    if (_currentStep < 3) {
      _pageCtrl.nextPage(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic);
    } else {
      _finishSetup();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageCtrl.previousPage(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final slideIn = Tween<Offset>(
      begin: const Offset(0, 0.05),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Row(
                    children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: _currentStep > 0 ? 1 : 0,
                        child: IconButton(
                          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
                              size: 20, color: colors.text),
                          onPressed: _currentStep > 0 ? _prevStep : null,
                        ),
                      ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (index) {
                            final active = index == _currentStep;
                            final completed = index < _currentStep;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 30 : 9,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active || completed
                                    ? colors.primary
                                    : colors.border,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            );
                          }),
                        ),
                      ),
                      TextButton(
                        onPressed: _finishSetup,
                        child: Text(
                          'Omitir',
                          style: TextStyle(
                              color: colors.subtext,
                              fontSize: 13,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _nextStep,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: Text(
                                _currentStep == 3 ? 'Empezar' : 'Continuar',
                                key: ValueKey(_currentStep == 3),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16),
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
    );
  }

  Widget _stepTitle(AppColors colors, String text) => Text(
        text,
        style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -0.8),
      );

  InputDecoration _fieldDecoration(AppColors colors, String hint) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: colors.subtext),
        filled: true,
        fillColor: colors.card,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: colors.primary, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      );

  Widget _buildStep1Profile(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _stepTitle(colors, 'Tu perfil'),
        const SizedBox(height: 28),
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            GestureDetector(
              onTap: _pickBanner,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.92, end: 1),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutBack,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Container(
                  height: 170,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    image: _bannerBytes != null
                        ? DecorationImage(
                            image: MemoryImage(_bannerBytes!),
                            fit: BoxFit.cover)
                        : null,
                    gradient: _bannerBytes == null
                        ? LinearGradient(
                            colors: [
                              colors.primary.withValues(alpha: 0.55),
                              colors.primary.withValues(alpha: 0.12),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const AdaptiveIcon(Icons.camera_alt_rounded,
                        color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -40,
              child: GestureDetector(
                onTap: _pickAvatar,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.bg,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: colors.primary.withValues(alpha: 0.2),
                    backgroundImage: _avatarBytes != null
                        ? MemoryImage(_avatarBytes!)
                        : null,
                    child: _avatarBytes == null
                        ? AdaptiveIcon(Icons.person_rounded,
                            size: 48, color: colors.primary)
                        : null,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 58),
        TextField(
          controller: _fullNameCtrl,
          style: TextStyle(
              color: colors.text, fontSize: 16, fontWeight: FontWeight.w600),
          decoration: _fieldDecoration(colors, 'Nombre'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _bioCtrl,
          maxLines: 3,
          style: TextStyle(color: colors.text, fontSize: 15),
          decoration: _fieldDecoration(colors, 'Biografía'),
        ),
      ],
    );
  }

  Widget _buildStep2Visuals(AppColors colors, ThemeProvider themeProvider) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _stepTitle(colors, 'Ambiente'),
        const SizedBox(height: 20),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB300).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const AdaptiveIcon(Icons.auto_awesome_rounded,
                  color: Color(0xFFFFB300), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Partículas',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: colors.text),
              ),
            ),
            Switch(
              value: _seasonalParticles,
              activeThumbColor: const Color(0xFFFFB300),
              onChanged: (v) => setState(() => _seasonalParticles = v),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          'Tema',
          style: TextStyle(
              color: colors.text, fontWeight: FontWeight.w800, fontSize: 20),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _buildThemeTile('dark', 'Kirux', const Color(0xFF00C853),
                const Color(0xFF0A0D14), themeProvider),
            const SizedBox(width: 12),
            _buildThemeTile('midnight', 'Midnight', const Color(0xFF3B82F6),
                const Color(0xFF0B0F19), themeProvider),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildThemeTile('cyberpunk', 'Cyberpunk', const Color(0xFFFF007A),
                const Color(0xFF13091F), themeProvider),
            const SizedBox(width: 12),
            _buildThemeTile('sunset', 'Sunset', const Color(0xFFFF7A00),
                const Color(0xFF1E1015), themeProvider),
          ],
        ),
      ],
    );
  }

  Widget _buildThemeTile(String key, String label, Color accent, Color bg,
      ThemeProvider themeProvider) {
    final selected = _selectedThemeKey == key;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedThemeKey = key);
          themeProvider.setTheme(key);
        },
        child: AnimatedScale(
          scale: selected ? 1.0 : 0.95,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            height: 96,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [accent.withValues(alpha: 0.55), bg],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 20,
                          offset: const Offset(0, 6))
                    ]
                  : [],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(radius: 6, backgroundColor: accent),
                    const Spacer(),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: selected ? 1 : 0,
                      child: AdaptiveIcon(Icons.check_circle_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ],
                ),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep3Notifications(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _stepTitle(colors, 'Notificaciones'),
        const SizedBox(height: 20),
        _buildNotifSwitch('Likes', Icons.favorite_rounded,
            const Color(0xFFEF4444), _notifLikes,
            (v) => setState(() => _notifLikes = v), colors),
        _buildNotifSwitch('Comentarios', Icons.chat_bubble_rounded,
            const Color(0xFF3B82F6), _notifComments,
            (v) => setState(() => _notifComments = v), colors),
        _buildNotifSwitch('Mensajes', Icons.mail_rounded,
            const Color(0xFF10B981), _notifDms,
            (v) => setState(() => _notifDms = v), colors),
        _buildNotifSwitch('Seguidores', Icons.person_add_rounded,
            const Color(0xFF8B5CF6), _notifFollows,
            (v) => setState(() => _notifFollows = v), colors),
        _buildNotifSwitch('Menciones', Icons.alternate_email_rounded,
            const Color(0xFFF59E0B), _notifMentions,
            (v) => setState(() => _notifMentions = v), colors),
      ],
    );
  }

  Widget _buildNotifSwitch(String title, IconData icon, Color color,
      bool value, Function(bool) onChanged, AppColors colors) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: AdaptiveIcon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: colors.text)),
          ),
          Switch(
              value: value,
              activeThumbColor: colors.primary,
              onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildStep4SecurityAndFollows(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _stepTitle(colors, 'Seguridad'),
        const SizedBox(height: 20),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF00C853).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const AdaptiveIcon(Icons.enhanced_encryption_rounded,
                  color: Color(0xFF00C853), size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text('2FA',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: colors.text)),
            ),
            Switch(
              value: _enable2FA,
              activeThumbColor: const Color(0xFF00C853),
              onChanged: (v) => setState(() => _enable2FA = v),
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
                    const SizedBox(height: 16),
                    TextField(
                      controller: _pinCtrl,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      style: TextStyle(
                          color: colors.text,
                          fontSize: 20,
                          letterSpacing: 6,
                          fontWeight: FontWeight.bold),
                      decoration:
                          _fieldDecoration(colors, 'PIN de 6 dígitos'),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      children: _backupCodes
                          .take(6)
                          .map((code) => Text(code,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF38C987),
                                  fontWeight: FontWeight.bold)))
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: _copyOrShareCodes,
                      icon: AdaptiveIcon(
                          _codesDownloadedOrCopied
                              ? Icons.check_circle_rounded
                              : Icons.download_rounded,
                          size: 18,
                          color: const Color(0xFF00C853)),
                      label: Text(
                        _codesDownloadedOrCopied
                            ? 'Códigos guardados'
                            : 'Guardar códigos',
                        style: const TextStyle(
                            color: Color(0xFF00C853),
                            fontSize: 14,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            Text('Sugerencias',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: colors.text)),
            const Spacer(),
            TextButton(
              onPressed: _isFollowingAll ? null : _followAll,
              child: Text(
                'Seguir a todos',
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_isLoadingSuggested)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
                child: CircularProgressIndicator(color: colors.primary)),
          )
        else
          ..._suggested.take(5).map((user) {
            final isFollowed = _followed.contains(user.id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundImage: user.avatarUrl.isNotEmpty
                        ? NetworkImage(user.avatarUrl)
                        : null,
                    child: user.avatarUrl.isEmpty
                        ? Text(user.username.isNotEmpty
                            ? user.username[0].toUpperCase()
                            : 'K')
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: colors.text)),
                        Text('@${user.username}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12)),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: () => _toggleFollow(user),
                    style: FilledButton.styleFrom(
                      backgroundColor: isFollowed
                          ? colors.primary.withValues(alpha: 0.18)
                          : colors.primary,
                      foregroundColor:
                          isFollowed ? colors.primary : colors.onPrimary,
                      elevation: 0,
                      minimumSize: const Size(72, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(isFollowed ? 'Siguiendo' : 'Seguir',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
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
        final opacity = (1 - distance * 1.1).clamp(0.0, 1.0);
        final scale = 1 - distance * 0.05;
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(delta * 36, 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}
