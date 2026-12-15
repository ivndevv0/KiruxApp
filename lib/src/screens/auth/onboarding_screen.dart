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

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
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
    _loadInitialUserData();
    _loadSuggested();
    _backupCodes = ApiService.generateBackupCodes();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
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
          duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    } else {
      _finishSetup();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageCtrl.previousPage(
          duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  if (_currentStep > 0)
                    IconButton(
                      icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
                          size: 20, color: colors.text),
                      onPressed: _prevStep,
                    )
                  else
                    const SizedBox(width: 40),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (index) {
                        final active = index == _currentStep;
                        final completed = index < _currentStep;
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 28 : 10,
                          height: 8,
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
                  _buildStep1Profile(colors),
                  _buildStep2Visuals(colors, themeProvider),
                  _buildStep3Notifications(colors),
                  _buildStep4SecurityAndFollows(colors),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _nextStep,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    elevation: 4,
                    shadowColor: colors.primary.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : Text(
                          _currentStep == 3
                              ? '¡Comenzar mi experiencia!'
                              : 'Continuar →',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1Profile(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        const SizedBox(height: 10),
        Text(
          'Personaliza tu Perfil ✨',
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.text,
              letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Text(
          'Elige cómo te verán los demás usuarios en Kirux. Puedes cambiar esto en cualquier momento.',
          style: TextStyle(fontSize: 14, color: colors.subtext, height: 1.4),
        ),
        const SizedBox(height: 24),
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            GestureDetector(
              onTap: _pickBanner,
              child: Container(
                height: 130,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.border),
                  image: _bannerBytes != null
                      ? DecorationImage(
                          image: MemoryImage(_bannerBytes!), fit: BoxFit.cover)
                      : null,
                  gradient: _bannerBytes == null
                      ? LinearGradient(
                          colors: [
                            colors.primary.withValues(alpha: 0.3),
                            const Color(0xFF1F2937)
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                ),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AdaptiveIcon(Icons.camera_alt_rounded,
                            color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text('Editar Banner',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -40,
              child: GestureDetector(
                onTap: _pickAvatar,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colors.bg,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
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
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                          color: AppTheme.primaryColor, shape: BoxShape.circle),
                      child: const AdaptiveIcon(Icons.edit_rounded,
                          color: Colors.white, size: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 56),
        Text('Nombre visible',
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: _fullNameCtrl,
          style: TextStyle(color: colors.text, fontSize: 15),
          decoration: InputDecoration(
            hintText: 'Tu nombre o apodo...',
            hintStyle: TextStyle(color: colors.subtext),
            filled: true,
            fillColor: colors.card,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.primary, width: 2)),
          ),
        ),
        const SizedBox(height: 16),
        Text('Biografía (Bio)',
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: _bioCtrl,
          maxLines: 3,
          style: TextStyle(color: colors.text, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Cuéntale a la comunidad algo sobre ti...',
            hintStyle: TextStyle(color: colors.subtext),
            filled: true,
            fillColor: colors.card,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.primary, width: 2)),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Visuals(AppColors colors, ThemeProvider themeProvider) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        const SizedBox(height: 10),
        Text(
          'Experiencia Visual & Partículas 🎨',
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.text,
              letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Text(
          'Configura los efectos dinámicos de partículas estacionales y el tema visual que más te guste.',
          style: TextStyle(fontSize: 14, color: colors.subtext, height: 1.4),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB300).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const AdaptiveIcon(Icons.auto_awesome_rounded,
                        color: Color(0xFFFFB300), size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Partículas y Clima Estacional',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Nieve en invierno, hojas otoñales y solsticios',
                          style: TextStyle(fontSize: 12, color: colors.subtext),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _seasonalParticles,
                    activeThumbColor: const Color(0xFFFFB300),
                    onChanged: (v) => setState(() => _seasonalParticles = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Tema de la Aplicación',
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildThemeCard('dark', 'Kirux Dark', const Color(0xFF00C853),
                const Color(0xFF0A0D14), themeProvider),
            const SizedBox(width: 12),
            _buildThemeCard('midnight', 'Midnight', const Color(0xFF3B82F6),
                const Color(0xFF0B0F19), themeProvider),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildThemeCard('cyberpunk', 'Cyberpunk', const Color(0xFFFF007A),
                const Color(0xFF13091F), themeProvider),
            const SizedBox(width: 12),
            _buildThemeCard('sunset', 'Sunset', const Color(0xFFFF7A00),
                const Color(0xFF1E1015), themeProvider),
          ],
        ),
      ],
    );
  }

  Widget _buildThemeCard(String key, String label, Color accent, Color bg,
      ThemeProvider themeProvider) {
    final selected = _selectedThemeKey == key;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedThemeKey = key);
          themeProvider.setTheme(key);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: selected ? accent : const Color(0xFF2A2E3D),
                width: selected ? 2 : 1),
            boxShadow: selected
                ? [
                    BoxShadow(
                        color: accent.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3))
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(radius: 6, backgroundColor: accent),
                  const Spacer(),
                  if (selected)
                    AdaptiveIcon(Icons.check_circle_rounded, color: accent, size: 18),
                ],
              ),
              const SizedBox(height: 12),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep3Notifications(AppColors colors) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        const SizedBox(height: 10),
        Text(
          'Ajustes de Notificaciones 🔔',
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.text,
              letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Text(
          'Personaliza las interacciones que deseas recibir en tu dispositivo.',
          style: TextStyle(fontSize: 14, color: colors.subtext, height: 1.4),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF00C853).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: const Color(0xFF00C853).withValues(alpha: 0.35)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdaptiveIcon(Icons.shield_rounded, color: Color(0xFF00C853), size: 24),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🔒 Mantenimiento, Actualizaciones y Seguridad',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Estas notificaciones críticas del sistema se mantienen siempre activas por la protección de tu cuenta y para informarte de paradas técnicas y nuevas funciones.',
                      style: TextStyle(
                          fontSize: 12, color: Color(0xFFB0B3B8), height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _buildNotifSwitch(
          'Likes e Interacciones',
          'Cuando alguien le da like a tus publicaciones',
          Icons.favorite_rounded,
          const Color(0xFFEF4444),
          _notifLikes,
          (v) => setState(() => _notifLikes = v),
          colors,
        ),
        _buildNotifSwitch(
          'Comentarios y Respuestas',
          'Cuando comentan en tus posts',
          Icons.chat_bubble_rounded,
          const Color(0xFF3B82F6),
          _notifComments,
          (v) => setState(() => _notifComments = v),
          colors,
        ),
        _buildNotifSwitch(
          'Mensajes Directos (DMs)',
          'Cuando recibes un mensaje privado',
          Icons.mail_rounded,
          const Color(0xFF10B981),
          _notifDms,
          (v) => setState(() => _notifDms = v),
          colors,
        ),
        _buildNotifSwitch(
          'Nuevos Seguidores',
          'Cuando alguien comienza a seguirte',
          Icons.person_add_rounded,
          const Color(0xFF8B5CF6),
          _notifFollows,
          (v) => setState(() => _notifFollows = v),
          colors,
        ),
        _buildNotifSwitch(
          'Menciones',
          'Cuando te etiquetan en un post',
          Icons.alternate_email_rounded,
          const Color(0xFFF59E0B),
          _notifMentions,
          (v) => setState(() => _notifMentions = v),
          colors,
        ),
      ],
    );
  }

  Widget _buildNotifSwitch(String title, String subtitle, IconData icon,
      Color color, bool value, Function(bool) onChanged, AppColors colors) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: AdaptiveIcon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.text)),
                Text(subtitle,
                    style: TextStyle(fontSize: 11, color: colors.subtext)),
              ],
            ),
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        const SizedBox(height: 10),
        Text(
          'Seguridad & Comunidad 🛡️',
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.text,
              letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Text(
          'Protege tu cuenta con 2FA y sigue a los primeros creadores recomendados.',
          style: TextStyle(fontSize: 14, color: colors.subtext, height: 1.4),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: _enable2FA ? const Color(0xFF00C853) : colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const AdaptiveIcon(Icons.enhanced_encryption_rounded,
                        color: Color(0xFF00C853), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Autenticación en Dos Pasos (2FA)',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: colors.text)),
                        Text('Protege tu acceso con un PIN seguro',
                            style:
                                TextStyle(fontSize: 11, color: colors.subtext)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _enable2FA,
                    activeThumbColor: const Color(0xFF00C853),
                    onChanged: (v) => setState(() => _enable2FA = v),
                  ),
                ],
              ),
              if (_enable2FA) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  style: TextStyle(
                      color: colors.text,
                      fontSize: 16,
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    hintText: 'Crea tu PIN de 6 dígitos',
                    hintStyle:
                        TextStyle(color: colors.subtext, letterSpacing: 0),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.2),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('Códigos de Recuperación de Cuenta:',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: colors.text)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: _backupCodes
                            .take(6)
                            .map((code) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(6)),
                                  child: Text(code,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.greenAccent,
                                          fontWeight: FontWeight.bold)),
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _copyOrShareCodes,
                        icon: AdaptiveIcon(
                            _codesDownloadedOrCopied
                                ? Icons.check_circle_rounded
                                : Icons.download_rounded,
                            size: 16,
                            color: const Color(0xFF00C853)),
                        label: Text(
                          _codesDownloadedOrCopied
                              ? 'Códigos Descargados / Copiados'
                              : 'Descargar / Guardar Códigos (.txt)',
                          style: const TextStyle(
                              color: Color(0xFF00C853),
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF00C853)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text('Cuentas Sugeridas',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.text)),
            const Spacer(),
            TextButton(
              onPressed: _isFollowingAll ? null : _followAll,
              child: Text(
                'Seguir todos',
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12),
              ),
            ),
          ],
        ),
        if (_isLoadingSuggested)
          Center(child: CircularProgressIndicator(color: colors.primary))
        else
          ..._suggested.take(5).map((user) {
            final isFollowed = _followed.contains(user.id);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border)),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundImage: user.avatarUrl.isNotEmpty
                        ? NetworkImage(user.avatarUrl)
                        : null,
                    child: user.avatarUrl.isEmpty
                        ? Text(user.username.isNotEmpty
                            ? user.username[0].toUpperCase()
                            : 'K')
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: colors.text)),
                        Text('@${user.username}',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 11)),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => _toggleFollow(user),
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          isFollowed ? colors.primary : Colors.transparent,
                      foregroundColor:
                          isFollowed ? Colors.white : colors.primary,
                      side: BorderSide(color: colors.primary),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      minimumSize: const Size(70, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(isFollowed ? 'Siguiendo' : 'Seguir',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
