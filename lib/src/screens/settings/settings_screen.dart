import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import '../../models/user/user_model.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/theme/theme_provider.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import '../system/legal_screen.dart';
import '../system/help_center_screen.dart';
import '../profile/edit_profile_screen.dart';
import '../auth/login_screen.dart';
import '../../widgets/sheets/account_switcher_sheet.dart';
import '../../services/theme/seasonal_service.dart';
import '../../services/system/performance_service.dart';
import '../../services/notifications/push_notification_service.dart';
import '../../services/system/accessibility_preferences.dart';
import 'active_sessions_screen.dart';

const _kLight = kThemeLight;
const _kDark = kThemeDark;
const _kMidnight = kThemeMidnight;
const _kCyberpunk = kThemeCyberpunk;
const _kSunset = kThemeSunset;
const _kAurora = kThemeAurora;
const _kNebula = kThemeNebula;
const _kSpring = kThemeSpring;
const _kAutumn = kThemeAutumn;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  bool _isSaving = false;
  bool _hasChanges = false;
  bool _isDiscarding = false;
  final TextEditingController _settingsSearchCtrl = TextEditingController();
  String _settingsSearch = '';

  bool _notifLikes = true;
  bool _notifComments = true;
  bool _notifFollows = true;
  bool _notifDms = true;
  bool _notifMentions = true;
  bool _notifUpdates = true;
  bool _accountPrivate = false;
  bool _showOnline = true;
  bool _showBirthDate = true;
  bool _allowTagging = true;
  String _dmPrivacy = 'everyone';
  bool _quietHoursEnabled = false;
  TimeOfDay _quietHoursStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietHoursEnd = const TimeOfDay(hour: 8, minute: 0);
  String _language = 'es';
  String _contentFilter = 'standard';
  String? _settingsUserId;
  bool _didInitializeUserSettings = false;

  String _cacheSize = 'Calculando...';
  String _appVersion = '0.3.5';
  int _appBuild = 17;
  bool _isClearingCache = false;
  bool _twoFactorEnabled = false;
  List<String> _backupCodes = [];
  int _backupCodesCount = 0;
  String? _twoFactorPhone;
  bool _phoneVerified = false;
  bool _hasLocalFile = false;
  List<String> _mutedWords = [];
  bool _ghostMode = false;

  static const _settingsSearchGroups = <String>[
    'notificaciones notification notifications notificacion likes comentarios seguidores mensajes directos menciones actualizaciones horario silencio',
    'seguridad security 2fa autenticacion dos pasos pin telefono verificado recuperacion recovery codigos dispositivos sessions sesiones activas historial cerrar sesion password contraseña',
    'privacidad privacy cuenta privada estado online etiquetado mensajes directos bloqueados bloquear desbloquear palabras silenciadas modo fantasma exportar datos perfil avatar banner foto imagen correo usuario nombre bio',
    'apariencia appearance theme tema color claro oscuro light dark modo texto tamano accesibilidad contraste idioma language filtro contenido movimiento reducir animaciones',
    'almacenamiento rendimiento cache limpiar animaciones reducir movimiento blur sombras ahorro datos haptica temporada accesibilidad',
    'actualizaciones version comprobar actualizar',
    'comunidad soporte discord',
    'cuentas account sesiones sessions dispositivo dispositivos cambiar cuenta agregar cuenta',
    'ayuda preguntas respuestas soporte',
    'legal terminos privacidad normas cookies almacenamiento',
    'logout salir cerrar sesion desconectar',
  ];

  String _normalizeSettingSearch(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[áàä]'), 'a')
      .replaceAll(RegExp(r'[éèë]'), 'e')
      .replaceAll(RegExp(r'[íìï]'), 'i')
      .replaceAll(RegExp(r'[óòö]'), 'o')
      .replaceAll(RegExp(r'[úùü]'), 'u')
      .replaceAll('ñ', 'n')
      .trim();

  bool _matchesSettingsGroup(String keywords) {
    final query = _normalizeSettingSearch(_settingsSearch);
    if (query.isEmpty) return true;
    final normalizedKeywords = _normalizeSettingSearch(keywords);
    return query.split(RegExp(r'\s+')).every(normalizedKeywords.contains);
  }

  bool get _hasSettingsSearchResults =>
      _settingsSearchGroups.any(_matchesSettingsGroup);

  @override
  void dispose() {
    _settingsSearchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initStorageAndVersion();
    _loadSecurity();
    _loadPrivacyPrefs();
  }

  Future<void> _loadPrivacyPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _mutedWords = prefs.getStringList('kirux_muted_words') ?? [];
          _ghostMode = prefs.getBool('kirux_ghost_mode') ?? false;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSecurity() async {
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final uid = auth.user?['id']?.toString();
      if (uid == null || uid.isEmpty) return;
      final sec = await ApiService.getSecuritySettings(uid);
      if (sec.isEmpty || !mounted) return;
      setState(() {
        _twoFactorEnabled = _settingBool(sec['two_factor_enabled']);
        _twoFactorPhone = sec['two_factor_phone']?.toString();
        _phoneVerified = _settingBool(sec['phone_verified']);
        _backupCodesCount = int.tryParse('${sec['backup_codes_count']}') ?? 0;
        if (!_twoFactorEnabled) {
          _backupCodes = [];
          _hasLocalFile = false;
        }
      });
    } catch (_) {
    }
  }

  Future<void> _show2FADialog() async {
    if (_isSaving) return;
    final pinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: _twoFactorPhone ?? '');
    final activating = !_twoFactorEnabled;
    bool busy = false;
    final codes = activating ? ApiService.generateBackupCodes() : _backupCodes;
    try {
      await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => StatefulBuilder(
                builder: (ctx, update) => AlertDialog(
                  title: Text(activating
                      ? 'Activar verificación con PIN'
                      : 'Verificación con PIN'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (activating) ...[
                      const Text(
                          'Elige un PIN de 6 dígitos. También recibirás códigos de recuperación. El teléfono es opcional y no se verifica por SMS.'),
                      TextField(
                          controller: pinCtrl,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6)
                          ],
                          decoration: const InputDecoration(
                              labelText: 'PIN de seguridad')),
                      TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                              labelText: 'Teléfono de contacto (opcional)')),
                    ] else ...[
                      Text(
                          'Tienes $_backupCodesCount códigos de recuperación disponibles.'),
                      const Text(
                          'Los códigos secretos se muestran al crearlos. Guarda la copia que recibiste al activar la verificación.'),
                      if (codes.isNotEmpty) SelectableText(codes.join('\n')),
                    ],
                  ])),
                  actions: [
                    TextButton(
                        onPressed: busy ? null : () => Navigator.pop(ctx),
                        child: const Text('Cerrar')),
                    FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final pin = pinCtrl.text.trim();
                                if (activating &&
                                    !RegExp(r'^\d{6}$').hasMatch(pin)) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Introduce un PIN de 6 dígitos')));
                                  return;
                                }
                                update(() => busy = true);
                                final success = activating
                                    ? await ApiService.enable2FA(
                                        pin: pin,
                                        backupCodes: codes,
                                        phone: phoneCtrl.text.trim())
                                    : await ApiService.disable2FA();
                                if (!mounted || !ctx.mounted) return;
                                update(() => busy = false);
                                if (!success) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'No se pudo guardar el cambio. Inténtalo de nuevo.')));
                                  return;
                                }
                                Navigator.pop(ctx);
                                setState(() {
                                  _backupCodes = activating ? codes : [];
                                  _backupCodesCount = _backupCodes.length;
                                });
                                await _loadSecurity();
                                if (!mounted) return;
                                if (activating) {
                                  await showDialog<void>(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (dialog) => AlertDialog(
                                            title: const Text(
                                                'Guarda tus códigos de recuperación'),
                                            content: SingleChildScrollView(
                                                child: SelectableText(
                                                    codes.join('\n'))),
                                            actions: [
                                              TextButton(
                                                  onPressed: () async {
                                                    await Clipboard.setData(
                                                        ClipboardData(
                                                            text: codes
                                                                .join('\n')));
                                                    if (dialog.mounted) {
                                                      Navigator.pop(dialog);
                                                    }
                                                  },
                                                  child: const Text(
                                                      'Copiar y cerrar')),
                                              TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(dialog),
                                                  child: const Text(
                                                      'Ya los he guardado'))
                                            ],
                                          ));
                                }
                              },
                        child: Text(busy
                            ? 'Guardando…'
                            : (activating ? 'Activar' : 'Desactivar'))),
                  ],
                ),
              ));
    } finally {
      pinCtrl.dispose();
      phoneCtrl.dispose();
    }
  }

  Future<void> _initStorageAndVersion() async {
    try {
      final info = await UpdateService.getCurrentAppVersion();
      if (mounted) {
        setState(() {
          _appVersion = info['version']?.toString() ?? '0.3.5';
          _appBuild = (info['build'] as int?) ?? 19;
        });
      }
    } catch (_) {}

    try {
      final tempDir = await getTemporaryDirectory();
      double totalBytes = 0;
      if (tempDir.existsSync()) {
        final list = tempDir.listSync(recursive: true);
        for (final file in list) {
          if (file is File) {
            totalBytes += file.lengthSync();
          }
        }
      }
      final mb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
      if (mounted) {
        setState(() => _cacheSize = '$mb MB');
      }
    } catch (_) {
      if (mounted) setState(() => _cacheSize = '0.0 MB');
    }
  }

  Future<void> _clearCache() async {
    if (_isClearingCache) return;
    setState(() => _isClearingCache = true);
    final colors = AppColors.of(context);
    try {
      try {
        await DefaultCacheManager().emptyCache();
      } catch (_) {}
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } catch (_) {}
      final tempDir = await getTemporaryDirectory();
      if (tempDir.existsSync()) {
        final list = tempDir.listSync();
        for (final file in list) {
          try {
            file.deleteSync(recursive: true);
          } catch (_) {}
        }
      }
      if (mounted) {
        setState(() {
          _cacheSize = '0.0 MB';
          _isClearingCache = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                AdaptiveIcon(Icons.cleaning_services_rounded,
                    color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Caché liberada correctamente'),
              ],
            ),
            backgroundColor: colors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isClearingCache = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = Provider.of<AuthService>(context);
    final u = auth.user;
    final uid = u?['id']?.toString();
    if (_didInitializeUserSettings && uid == _settingsUserId) return;
    _didInitializeUserSettings = true;
    _settingsUserId = uid;
    _hasChanges = false;
    _notifLikes = _settingBool(u?['notif_likes'], true);
    _notifComments = _settingBool(u?['notif_comments'], true);
    _notifFollows = _settingBool(u?['notif_follows'], true);
    _notifDms = _settingBool(u?['notif_dms'], true);
    _notifMentions = _settingBool(u?['notif_mentions'], true);
    _notifUpdates = _settingBool(u?['notif_updates'], true);
    _quietHoursEnabled = _settingBool(u?['quiet_hours_enabled'], false);
    _quietHoursStart = _parseQuietTime(u?['quiet_hours_start']) ??
        const TimeOfDay(hour: 22, minute: 0);
    _quietHoursEnd = _parseQuietTime(u?['quiet_hours_end']) ??
        const TimeOfDay(hour: 8, minute: 0);
    _language = _normalizeLanguage(u?['language']);
    _contentFilter = _normalizeContentFilter(u?['content_filter']);
    _accountPrivate = _settingBool(u?['account_private'], false);
    _showOnline = _settingBool(u?['show_online'], true);
    _showBirthDate = _settingBool(u?['show_birth_date'], true);
    _allowTagging = _settingBool(u?['allow_tagging'], true);
    final dm = u?['dm_privacy']?.toString();
    _dmPrivacy = const {'everyone', 'following', 'none'}.contains(dm)
        ? dm!
        : 'everyone';
  }

  String _normalizeLanguage(dynamic value) {
    final language = value?.toString().trim().toLowerCase() ?? '';
    if (language.startsWith('en') || language == 'english') return 'en';
    if (language.startsWith('pt') || language == 'portugues') return 'pt';
    if (language.startsWith('fr') || language == 'francais') return 'fr';
    return 'es';
  }

  String _normalizeContentFilter(dynamic value) {
    switch (value?.toString().trim().toLowerCase()) {
      case 'strict':
        return 'strict';
      case 'off':
      case 'none':
      case 'disabled':
        return 'off';
      default:
        return 'standard';
    }
  }

  bool _settingBool(dynamic value, [bool fallback = false]) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      if (value.toLowerCase() == 'true' || value == '1') return true;
      if (value.toLowerCase() == 'false' || value == '0') return false;
    }
    return fallback;
  }

  TimeOfDay? _parseQuietTime(dynamic value) {
    if (value == null) return null;
    final parts = value.toString().split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null || hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  Future<void> _pickQuietHoursTime({required bool isStart}) async {
    final initial = isStart ? _quietHoursStart : _quietHoursEnd;
    final selected =
        await showTimePicker(context: context, initialTime: initial);
    if (selected == null || !mounted) return;
    setState(() {
      if (isStart) {
        _quietHoursStart = selected;
      } else {
        _quietHoursEnd = selected;
      }
      _hasChanges = true;
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final auth = Provider.of<AuthService>(context, listen: false);
    final colors = AppColors.of(context);
    try {
      await ApiService.updateUserSettings({
        'notif_likes': _notifLikes,
        'notif_comments': _notifComments,
        'notif_follows': _notifFollows,
        'notif_dms': _notifDms,
        'notif_mentions': _notifMentions,
        'notif_updates': _notifUpdates,
        'quiet_hours_enabled': _quietHoursEnabled,
        'quiet_hours_start':
            '${_quietHoursStart.hour.toString().padLeft(2, '0')}:${_quietHoursStart.minute.toString().padLeft(2, '0')}',
        'quiet_hours_end':
            '${_quietHoursEnd.hour.toString().padLeft(2, '0')}:${_quietHoursEnd.minute.toString().padLeft(2, '0')}',
        'quiet_hours_timezone_offset_minutes':
            DateTime.now().timeZoneOffset.inMinutes,
        'language': _language,
        'content_filter': _contentFilter,
      });
      await PushNotificationService.syncNotificationPreferences({
        'notif_likes': _notifLikes,
        'notif_comments': _notifComments,
        'notif_follows': _notifFollows,
        'notif_dms': _notifDms,
        'notif_mentions': _notifMentions,
        'notif_updates': _notifUpdates,
        'quiet_hours_enabled': _quietHoursEnabled,
        'quiet_hours_start':
            '${_quietHoursStart.hour.toString().padLeft(2, '0')}:${_quietHoursStart.minute.toString().padLeft(2, '0')}',
        'quiet_hours_end':
            '${_quietHoursEnd.hour.toString().padLeft(2, '0')}:${_quietHoursEnd.minute.toString().padLeft(2, '0')}',
      });
      final currentUser = auth.user;
      if (currentUser != null) {
        final user = UserModel.fromJson(Map<String, dynamic>.from(currentUser));
        await ApiService.updateProfile(
          fullName: user.fullName,
          username: user.username,
          accountPrivate: _accountPrivate,
          showOnline: _showOnline,
          showBirthDate: _showBirthDate,
          allowTagging: _allowTagging,
          dmPrivacy: _dmPrivacy,
        );
      }
      try {
        await auth.refreshProfile();
      } catch (_) {
      }
      if (mounted) {
        setState(() => _hasChanges = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Row(children: [
            AdaptiveIcon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('Configuración guardada'),
          ]),
          backgroundColor: colors.primary,
          behavior: SnackBarBehavior.floating,
        ));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _confirmDiscardSettings() async {
    if (_isSaving || !_hasChanges) return false;
    final colors = AppColors.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.cardElevated,
        title: Text('¿Descartar cambios?',
            style: TextStyle(color: colors.text, fontWeight: FontWeight.w800)),
        content: Text('Tus ajustes pendientes todavía no se han guardado.',
            style: TextStyle(color: colors.subtext)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Seguir editando')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Descartar')),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _showBlockedUsersSheet() async {
    final colors = AppColors.of(context);
    List<UserModel> blocked = [];
    bool loading = true;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          if (loading) {
            ApiService.getBlockedUsers().then((list) {
              if (ctx.mounted) {
                setSheetState(() {
                  blocked = list;
                  loading = false;
                });
              }
            });
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    AdaptiveIcon(Icons.person_off_rounded,
                        color: colors.primary, size: 24),
                    const SizedBox(width: 10),
                    Text(
                      'Usuarios Bloqueados',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Los usuarios bloqueados no pueden ver tus publicaciones ni enviarte mensajes.',
                  style: TextStyle(fontSize: 13, color: colors.subtext),
                ),
                const SizedBox(height: 16),
                if (loading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: CircularProgressIndicator(color: colors.primary),
                    ),
                  )
                else if (blocked.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Center(
                      child: Column(
                        children: [
                          AdaptiveIcon(Icons.check_circle_outline_rounded,
                              size: 48, color: colors.subtext),
                          const SizedBox(height: 12),
                          Text(
                            'No tienes usuarios bloqueados',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: blocked.length,
                      separatorBuilder: (_, __) =>
                          Divider(color: colors.border, height: 1),
                      itemBuilder: (context, i) {
                        final u = blocked[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: colors.border,
                            backgroundImage: u.avatarUrl.isNotEmpty
                                ? NetworkImage(u.avatarUrl)
                                : null,
                            child: u.avatarUrl.isEmpty
                                ? Text(u.username[0].toUpperCase(),
                                    style: TextStyle(color: colors.text))
                                : null,
                          ),
                          title: Text(
                            u.fullName.isNotEmpty
                                ? u.fullName
                                : '@${u.username}',
                            style: TextStyle(
                                color: colors.text,
                                fontWeight: FontWeight.w600,
                                fontSize: 14),
                          ),
                          subtitle: Text(
                            '@${u.username}',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          trailing: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.greenAccent,
                            ),
                            onPressed: () async {
                              final ok = await ApiService.unblockUser(u.id);
                              if (ok) {
                                setSheetState(() {
                                  blocked.removeAt(i);
                                });
                              }
                            },
                            child: const Text('Desbloquear'),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showMutedWordsSheet() async {
    final colors = AppColors.of(context);
    final textCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const AdaptiveIcon(Icons.block_rounded,
                          color: Colors.redAccent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Palabras Silenciadas',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: colors.text,
                            ),
                          ),
                          Text(
                            'Oculta automáticamente posts que contengan estas palabras',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: textCtrl,
                        style: TextStyle(color: colors.text, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Añadir palabra o frase...',
                          hintStyle: TextStyle(color: colors.subtext),
                          filled: true,
                          fillColor: colors.inputBg,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                        onSubmitted: (val) async {
                          final word = val.trim().toLowerCase();
                          if (word.isNotEmpty && !_mutedWords.contains(word)) {
                            final updated = List<String>.from(_mutedWords)
                              ..add(word);
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setStringList(
                                'kirux_muted_words', updated);
                            setState(() => _mutedWords = updated);
                            setSheetState(() {});
                            textCtrl.clear();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final word = textCtrl.text.trim().toLowerCase();
                        if (word.isNotEmpty && !_mutedWords.contains(word)) {
                          final updated = List<String>.from(_mutedWords)
                            ..add(word);
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setStringList(
                              'kirux_muted_words', updated);
                          setState(() => _mutedWords = updated);
                          setSheetState(() {});
                          textCtrl.clear();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Añadir',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_mutedWords.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        'No tienes ninguna palabra silenciada.',
                        style: TextStyle(color: colors.subtext, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _mutedWords.map((w) {
                          return Chip(
                            backgroundColor: colors.inputBg,
                            label: Text(w,
                                style: TextStyle(
                                    color: colors.text, fontSize: 12)),
                            deleteIcon: AdaptiveIcon(Icons.close_rounded,
                                size: 16, color: colors.subtext),
                            onDeleted: () async {
                              final updated = List<String>.from(_mutedWords)
                                ..remove(w);
                              final prefs =
                                  await SharedPreferences.getInstance();
                              await prefs.setStringList(
                                  'kirux_muted_words', updated);
                              setState(() => _mutedWords = updated);
                              setSheetState(() {});
                            },
                            side: BorderSide(color: colors.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final perf = Provider.of<PerformanceService>(context);
    final isDark = colors.isDark;
    final bgColor = colors.bg;
    final cardBg = colors.card;
    final borderColor = colors.border;
    final textColor = colors.text;
    final subtextColor = colors.subtext;

    return PopScope(
      canPop: !_hasChanges && !_isSaving,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop || _isDiscarding || !_hasChanges || _isSaving) return;
        _isDiscarding = true;
        final navigator = Navigator.of(context);
        final discard = await _confirmDiscardSettings();
        _isDiscarding = false;
        if (!mounted || !discard) return;
        setState(() => _hasChanges = false);
        navigator.pop();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 64,
          centerTitle: false,
          scrolledUnderElevation: 0.5,
          leading: IconButton(
            icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: textColor),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Ajustes y Privacidad',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 22,
                  letterSpacing: -0.4,
                  color: textColor)),
          actions: [
            if (_isSaving)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: colors.primary)),
              )
            else
              TextButton(
                onPressed: _hasChanges ? _save : null,
                child: Text('Guardar',
                    style: TextStyle(
                        color: _hasChanges ? colors.primary : subtextColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 15)),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextField(
              controller: _settingsSearchCtrl,
              onChanged: (value) => setState(() => _settingsSearch = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar ajustes: privacidad, 2FA, tema…',
                prefixIcon: const AdaptiveIcon(Icons.search_rounded),
                suffixIcon: _settingsSearch.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar búsqueda',
                        onPressed: () {
                          _settingsSearchCtrl.clear();
                          setState(() => _settingsSearch = '');
                        },
                        icon: const AdaptiveIcon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: cardBg,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: borderColor)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: borderColor)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.primary, width: 1.5)),
              ),
            ),
            const SizedBox(height: 16),
            if (_settingsSearch.isNotEmpty && !_hasSettingsSearchResults)
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
                child: Column(children: [
                  AdaptiveIcon(Icons.search_off_rounded, size: 36, color: subtextColor),
                  const SizedBox(height: 10),
                  Text('No encontramos ese ajuste',
                      style: TextStyle(
                          color: textColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Prueba con otra palabra, como “tema” o “sesiones”.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: subtextColor, fontSize: 12)),
                ]),
              ),
            if (_matchesSettingsGroup(_settingsSearchGroups[0]))
              _SettingsSection(
                title: 'Notificaciones',
                icon: Icons.notifications_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _SwitchTile(
                      icon: Icons.favorite_rounded,
                      title: 'Likes',
                      subtitle: 'Cuando alguien le da like a tus publicaciones',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifLikes,
                      onChanged: (v) => setState(() {
                            _notifLikes = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.comment_rounded,
                      title: 'Comentarios',
                      subtitle: 'Cuando alguien comenta tus publicaciones',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifComments,
                      onChanged: (v) => setState(() {
                            _notifComments = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.person_add_rounded,
                      title: 'Nuevos seguidores',
                      subtitle: 'Cuando alguien te empieza a seguir',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifFollows,
                      onChanged: (v) => setState(() {
                            _notifFollows = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.mail_rounded,
                      title: 'Mensajes directos',
                      subtitle: 'Cuando recibes un mensaje privado',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifDms,
                      onChanged: (v) => setState(() {
                            _notifDms = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.alternate_email_rounded,
                      title: 'Menciones',
                      subtitle: 'Cuando te mencionan en una publicación',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifMentions,
                      onChanged: (v) => setState(() {
                            _notifMentions = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.system_update_rounded,
                      title: 'Actualizaciones de Kirux',
                      subtitle: 'Novedades y anuncios importantes',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _notifUpdates,
                      onChanged: (v) => setState(() {
                            _notifUpdates = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.bedtime_rounded,
                      title: 'Horario de silencio',
                      subtitle: 'Pausa los avisos push durante estas horas',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _quietHoursEnabled,
                      onChanged: (v) => setState(() {
                            _quietHoursEnabled = v;
                            _hasChanges = true;
                          })),
                  if (_quietHoursEnabled) ...[
                    _LinkTile(
                      icon: Icons.nightlight_round,
                      title: 'Desde las ${_quietHoursStart.format(context)}',
                      subtitle: 'Inicio del horario de silencio',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () => _pickQuietHoursTime(isStart: true),
                    ),
                    _LinkTile(
                      icon: Icons.wb_sunny_outlined,
                      title: 'Hasta las ${_quietHoursEnd.format(context)}',
                      subtitle: 'Fin del horario de silencio',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () => _pickQuietHoursTime(isStart: false),
                    ),
                  ],
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: colors.primary.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: AdaptiveIcon(Icons.shield_rounded,
                              color: colors.primary, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Mantenimiento y Seguridad Crítica',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: textColor)),
                              const SizedBox(height: 3),
                              Text(
                                  'Siempre activas para avisarte de paradas técnicas y proteger tu acceso.',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: subtextColor,
                                      height: 1.3)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[1]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[1]))
              _SettingsSection(
                title: 'Seguridad, 2FA y Teléfono',
                icon: Icons.security_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.enhanced_encryption_rounded,
                    title: 'Autenticación en Dos Pasos (2FA)',
                    subtitle: _twoFactorEnabled
                        ? 'Activado con Teléfono y Archivo Seguro'
                        : 'Desactivado — Toca para verificar tu número',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: _twoFactorEnabled
                        ? const Color(0xFF00C853)
                        : subtextColor,
                    onTap: _show2FADialog,
                  ),
                  if (_twoFactorEnabled) ...[
                    _LinkTile(
                      icon: Icons.phone_android_rounded,
                      title: 'Teléfono Verificado',
                      subtitle: _twoFactorPhone != null
                          ? '$_twoFactorPhone (${_phoneVerified ? 'Verificado ✓' : 'Confirmado'})'
                          : 'Número confirmado',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: const Color(0xFF00C853),
                      onTap: _show2FADialog,
                    ),
                    _LinkTile(
                      icon: Icons.security_update_good_rounded,
                      title: 'Archivo de Seguridad Local',
                      subtitle: _hasLocalFile
                          ? 'kirux_2fa_verification.json (Activo en app)'
                          : 'Sincronizado en la nube',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: const Color(0xFF00E5FF),
                      onTap: _show2FADialog,
                    ),
                    _LinkTile(
                      icon: Icons.download_for_offline_rounded,
                      title: 'Códigos de Recuperación Descargables',
                      subtitle:
                          '$_backupCodesCount códigos de rescate disponibles',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: _show2FADialog,
                    ),
                  ],
                  _LinkTile(
                    icon: Icons.devices_rounded,
                    title: 'Sesiones y dispositivos',
                    subtitle:
                        'Revisa los accesos y cierra sesiones desconocidas',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ActiveSessionsScreen()),
                    ),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[2]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[2]))
              _SettingsSection(
                title: 'Privacidad y Seguridad',
                icon: Icons.lock_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _SwitchTile(
                      icon: Icons.lock_rounded,
                      title: 'Cuenta privada',
                      subtitle: 'Solo tus seguidores ven tus publicaciones',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _accountPrivate,
                      onChanged: (v) => setState(() {
                            _accountPrivate = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.wifi_tethering_rounded,
                      title: 'Mostrar estado en línea',
                      subtitle: 'Otros ven cuando estás activo',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _showOnline,
                      onChanged: (v) => setState(() {
                            _showOnline = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.cake_rounded,
                      title: 'Mostrar fecha de nacimiento',
                      subtitle: 'Visible en tu perfil público',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _showBirthDate,
                      onChanged: (v) => setState(() {
                            _showBirthDate = v;
                            _hasChanges = true;
                          })),
                  _SwitchTile(
                      icon: Icons.local_offer_rounded,
                      title: 'Permitir etiquetado',
                      subtitle: 'Otros pueden etiquetarte',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _allowTagging,
                      onChanged: (v) => setState(() {
                            _allowTagging = v;
                            _hasChanges = true;
                          })),
                  _DropdownTile(
                      icon: Icons.message_rounded,
                      title: 'Mensajes directos',
                      subtitle: '¿Quién puede enviarte mensajes?',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _dmPrivacy,
                      items: const [
                        DropdownMenuItem(value: 'everyone', child: Text('Todos')),
                        DropdownMenuItem(
                            value: 'following',
                            child: Text('Solo quienes sigo')),
                        DropdownMenuItem(value: 'none', child: Text('Nadie')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _dmPrivacy = v;
                            _hasChanges = true;
                          });
                        }
                      }),
                  _LinkTile(
                    icon: Icons.edit_rounded,
                    title: 'Editar privacidad',
                    subtitle:
                        'Cuenta privada, estado en línea, etiquetado y DMs',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () async {
                      final auth =
                          Provider.of<AuthService>(context, listen: false);
                      final u = auth.user;
                      if (u == null) return;
                      final user =
                          UserModel.fromJson(Map<String, dynamic>.from(u));
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => EditProfileScreen(user: user)),
                      );
                    },
                  ),
                  _LinkTile(
                    icon: Icons.block_rounded,
                    title: 'Palabras Silenciadas',
                    subtitle: _mutedWords.isEmpty
                        ? 'Sin palabras silenciadas'
                        : '${_mutedWords.length} palabra(s) oculta(s) del feed',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: _showMutedWordsSheet,
                  ),
                  _LinkTile(
                    icon: Icons.person_off_rounded,
                    title: 'Usuarios Bloqueados',
                    subtitle: 'Gestionar y desbloquear cuentas bloqueadas',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: _showBlockedUsersSheet,
                  ),
                  _SwitchTile(
                    icon: Icons.visibility_off_rounded,
                    title: 'Modo Fantasma',
                    subtitle:
                        'Navega de forma discreta sin emitir lecturas de mensaje',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: _ghostMode,
                    onChanged: (v) async {
                      setState(() => _ghostMode = v);
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('kirux_ghost_mode', v);
                    },
                  ),
                  _LinkTile(
                    icon: Icons.download_outlined,
                    title: 'Exportar mis datos',
                    subtitle:
                        'Descarga una copia de toda tu actividad en Kirux',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          backgroundColor: colors.cardElevated,
                          title: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: AdaptiveIcon(Icons.download_outlined,
                                    color: colors.primary, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Text('Exportar datos',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: textColor,
                                      fontSize: 17)),
                            ],
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Se generará un archivo con toda tu actividad en Kirux:',
                                style: TextStyle(
                                    color: subtextColor, fontSize: 13),
                              ),
                              const SizedBox(height: 12),
                              ...[
                                '✓ Publicaciones y comentarios',
                                '✓ Mensajes directos',
                                '✓ Perfil e información personal',
                                '✓ Seguidos y seguidores',
                                '✓ Actividad y estadísticas',
                              ].map((item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(item,
                                        style: TextStyle(
                                            color: subtextColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500)),
                                  )),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: colors.primary
                                          .withValues(alpha: 0.2)),
                                ),
                                child: Row(
                                  children: [
                                    AdaptiveIcon(Icons.info_outline_rounded,
                                        color: colors.primary, size: 14),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'El proceso puede tardar unos minutos. Recibirás una notificación cuando esté listo.',
                                        style: TextStyle(
                                            color: colors.primary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text('Cancelar',
                                  style: TextStyle(color: subtextColor)),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.pop(ctx, true),
                              icon:
                                  const AdaptiveIcon(Icons.download_outlined, size: 16),
                              label: const Text('Exportar',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (ok != true || !mounted) return;

                      setState(() => _isSaving = true);
                      try {
                        final result = await ApiService.exportUserData();
                        if (result != null) {
                          final msg = result['message']?.toString() ??
                              result['url']?.toString() ??
                              'Exportación solicitada correctamente';
                          messenger.showSnackBar(SnackBar(
                            content: Row(
                              children: [
                                AdaptiveIcon(Icons.check_circle_outline_rounded,
                                    color: colors.isDark
                                        ? Colors.black
                                        : Colors.white,
                                    size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(msg,
                                        style: const TextStyle(fontSize: 13))),
                              ],
                            ),
                            backgroundColor: colors.primary,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            duration: const Duration(seconds: 5),
                          ));
                        } else {
                          messenger.showSnackBar(SnackBar(
                            content: const Text(
                                'No se pudo solicitar la exportación. Inténtalo más tarde.'),
                            backgroundColor: colors.error,
                            behavior: SnackBarBehavior.floating,
                          ));
                        }
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(
                          content: Text('Error: $e'),
                          backgroundColor: colors.error,
                          behavior: SnackBarBehavior.floating,
                        ));
                      } finally {
                        if (mounted) setState(() => _isSaving = false);
                      }
                    },
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[3]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[3]))
              _SettingsSection(
                title: 'Apariencia',
                icon: Icons.palette_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  ValueListenableBuilder<AccessibilityOptions>(
                    valueListenable: AccessibilityPreferences.options,
                    builder: (context, options, _) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            AdaptiveIcon(Icons.text_fields_rounded,
                                color: colors.primary, size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                  'Tamaño del texto: ${(options.textScale * 100).round()}%',
                                  style: TextStyle(
                                      color: textColor,
                                      fontWeight: FontWeight.w600)),
                            ),
                            IconButton(
                              tooltip: 'Restablecer tamaño del texto',
                              onPressed: () =>
                                  AccessibilityPreferences.setTextScale(1),
                              icon: const AdaptiveIcon(Icons.restart_alt_rounded),
                            ),
                          ]),
                          Slider(
                            min: 0.9,
                            max: 1.4,
                            divisions: 10,
                            value: options.textScale,
                            semanticFormatterCallback: (value) =>
                                'Tamaño del texto ${(value * 100).round()} por ciento',
                            onChanged: (value) =>
                                AccessibilityPreferences.setTextScale(value),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: Text('Respeta también el tamaño del sistema',
                                style: TextStyle(
                                    color: subtextColor, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ValueListenableBuilder<AccessibilityOptions>(
                    valueListenable: AccessibilityPreferences.options,
                    builder: (context, options, _) => _SwitchTile(
                      icon: Icons.contrast_rounded,
                      title: 'Contraste alto',
                      subtitle:
                          'Mejora la lectura de textos, bordes y controles',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: options.highContrast,
                      onChanged: AccessibilityPreferences.setHighContrast,
                    ),
                  ),
                  _ThemeSelectorTile(
                    textColor: textColor,
                    subtextColor: subtextColor,
                    borderColor: borderColor,
                  ),
                  _DropdownTile(
                      icon: Icons.language_rounded,
                      title: 'Idioma',
                      subtitle: 'Idioma de la interfaz',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _language,
                      items: const [
                        DropdownMenuItem(value: 'es', child: Text('Español')),
                        DropdownMenuItem(value: 'en', child: Text('English')),
                        DropdownMenuItem(value: 'pt', child: Text('Português')),
                        DropdownMenuItem(value: 'fr', child: Text('Français')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _language = v;
                            _hasChanges = true;
                          });
                        }
                      }),
                  _DropdownTile(
                      icon: Icons.filter_alt_rounded,
                      title: 'Filtro de contenido',
                      subtitle: 'Nivel de moderación del feed',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      value: _contentFilter,
                      items: const [
                        DropdownMenuItem(
                            value: 'strict', child: Text('Estricto')),
                        DropdownMenuItem(
                            value: 'standard', child: Text('Estándar')),
                        DropdownMenuItem(
                            value: 'off', child: Text('Sin filtro')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _contentFilter = v;
                            _hasChanges = true;
                          });
                        }
                      }),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[4]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[4]))
              _SettingsSection(
                title: 'Almacenamiento y rendimiento',
                icon: Icons.speed_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: AdaptiveIcon(Icons.cleaning_services_rounded,
                              color: colors.primary, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Caché de la app',
                                  style: TextStyle(
                                      color: textColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)),
                              const SizedBox(height: 2),
                              Text(
                                  'Archivos temporales e imágenes: $_cacheSize',
                                  style: TextStyle(
                                      color: subtextColor, fontSize: 12)),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _isClearingCache ? null : _clearCache,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.inputBg,
                            foregroundColor: colors.primary,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: colors.border),
                            ),
                          ),
                          child: _isClearingCache
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: colors.primary))
                              : const Text('Limpiar',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                  _SwitchTile(
                    icon: Icons.animation_rounded,
                    title: 'Reducir movimiento',
                    subtitle: 'Desactiva efectos y transiciones animadas',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: !perf.animationsEnabled,
                    onChanged: (v) => perf.setAnimationsEnabled(!v),
                  ),
                  _SwitchTile(
                    icon: Icons.blur_on_rounded,
                    title: 'Efectos de desenfoque (Blur)',
                    subtitle: 'Fondos translúcidos y efecto vidrio',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: perf.enableBlur,
                    onChanged: (v) => perf.setEnableBlur(v),
                  ),
                  _SwitchTile(
                    icon: Icons.wb_shade_rounded,
                    title: 'Sombras avanzadas',
                    subtitle: 'Profundidad visual y relieve en tarjetas',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: perf.enableShadows,
                    onChanged: (v) => perf.setEnableShadows(v),
                  ),
                  _SwitchTile(
                    icon: Icons.data_saver_on_rounded,
                    title: 'Ahorro de datos',
                    subtitle: 'Reduce calidad de imágenes en conexiones lentas',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: perf.dataSaver,
                    onChanged: (v) => perf.setDataSaver(v),
                  ),
                  _SwitchTile(
                    icon: Icons.vibration_rounded,
                    title: 'Respuesta háptica',
                    subtitle: 'Vibraciones sutiles al interactuar',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: perf.haptics,
                    onChanged: (v) => perf.setHaptics(v),
                  ),
                  _SwitchTile(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Animaciones de temporada',
                    subtitle: 'Efectos climáticos y festivos en el perfil',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: SeasonalService.isEnabled,
                    onChanged: (v) async {
                      await SeasonalService.setEnabled(v);
                      setState(() {});
                    },
                  ),
                  _DropdownTile(
                    icon: Icons.public_rounded,
                    title: 'Hemisferio de temporadas',
                    subtitle: 'Ajuste climático (Verano en Argentina vs Rusia)',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    value: SeasonalService.hemispherePref,
                    items: const [
                      DropdownMenuItem(
                          value: 'auto', child: Text('Automático (por país)')),
                      DropdownMenuItem(
                          value: 'north', child: Text('Hemisferio Norte')),
                      DropdownMenuItem(
                          value: 'south', child: Text('Hemisferio Sur')),
                    ],
                    onChanged: (v) async {
                      if (v != null) {
                        await SeasonalService.setHemisphere(v);
                        setState(() {});
                      }
                    },
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[5]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[5]))
              _SettingsSection(
                title: 'Actualizaciones de Kirux',
                icon: Icons.system_update_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Comprobar actualizaciones',
                    subtitle:
                        'Versión instalada: v$_appVersion (Build $_appBuild)',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => UpdateService.showVersionBottomSheet(context),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[6]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[6]))
              _SettingsSection(
                title: 'Comunidad y Soporte',
                icon: Icons.groups_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.discord,
                    title: 'Servidor Oficial de Discord',
                    subtitle: 'Comunidad, soporte, noticias y nuevas versiones',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => UrlHelper.launchDiscord(),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[7]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[7]))
              _SettingsSection(
                title: 'Cuentas y Sesiones',
                icon: Icons.manage_accounts_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.devices_rounded,
                    title: 'Dispositivos conectados',
                    subtitle: 'Consulta y cierra las sesiones de tu cuenta',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ActiveSessionsScreen())),
                  ),
                  Consumer<AuthService>(
                    builder: (context, auth, _) => _LinkTile(
                      icon: Icons.swap_horiz_rounded,
                      title: 'Cambiar de cuenta',
                      subtitle:
                          '${auth.savedAccounts.length} de ${AuthService.maxAccounts} cuentas guardadas',
                      isDark: isDark,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () => AccountSwitcherSheet.show(context),
                    ),
                  ),
                  Consumer<AuthService>(
                    builder: (context, auth, _) => _LinkTile(
                      icon: Icons.person_add_alt_1_rounded,
                      title: 'Añadir cuenta',
                      subtitle: auth.canAddAccount
                          ? 'Inicia sesión con otra cuenta (máx. 3)'
                          : 'Límite alcanzado (máx. 3 cuentas)',
                      isDark: isDark,
                      textColor: auth.canAddAccount ? textColor : subtextColor,
                      subtextColor: subtextColor,
                      onTap: () {
                        if (auth.canAddAccount) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const LoginScreen(isAddingAccount: true),
                            ),
                          );
                        } else {
                          AccountSwitcherSheet.show(context);
                        }
                      },
                    ),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[8]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[8]))
              _SettingsSection(
                title: 'Centro de ayuda',
                icon: Icons.help_center_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.question_answer_rounded,
                    title: 'Preguntas y respuestas',
                    subtitle: 'Resuelve tus dudas frecuentes sin abrir tickets',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const HelpCenterScreen())),
                  ),
                  _LinkTile(
                    icon: Icons.support_agent_rounded,
                    title: 'Comunidad Oficial en Discord',
                    subtitle: 'Soporte comunitario y anuncios oficiales',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () =>
                        UrlHelper.openUrl('https://discord.gg/K8FQrFj7mK'),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[9]))
              const SizedBox(height: 16),
            if (_matchesSettingsGroup(_settingsSearchGroups[9]))
              _SettingsSection(
                title: 'Información legal',
                icon: Icons.gavel_rounded,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
                children: [
                  _LinkTile(
                    icon: Icons.description_outlined,
                    title: 'Términos y condiciones',
                    subtitle: 'Condiciones de uso de Kirux',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const TermsScreen())),
                  ),
                  _LinkTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Política de privacidad',
                    subtitle: 'Cómo gestionamos tus datos',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const PrivacyScreen())),
                  ),
                  _LinkTile(
                    icon: Icons.people_outline_rounded,
                    title: 'Normas de la comunidad',
                    subtitle: 'Guía de convivencia y respeto',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CommunityGuidelinesScreen())),
                  ),
                  _LinkTile(
                    icon: Icons.cookie_outlined,
                    title: 'Almacenamiento y cookies',
                    subtitle: 'Uso de datos locales en tu dispositivo',
                    isDark: isDark,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CookiesScreen())),
                  ),
                ],
              ),
            if (_settingsSearch.isEmpty ||
                _matchesSettingsGroup(_settingsSearchGroups[10]))
              const SizedBox(height: 24),
            if (_matchesSettingsGroup(_settingsSearchGroups[10]))
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () async {
                      final auth =
                          Provider.of<AuthService>(context, listen: false);
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          backgroundColor: colors.cardElevated,
                          title: Text('Cerrar sesión',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: textColor)),
                          content: Text(
                              '¿Estás seguro de que quieres cerrar sesión?',
                              style: TextStyle(color: subtextColor)),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text('Cancelar',
                                  style: TextStyle(color: subtextColor)),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Cerrar sesión',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && mounted) {
                        await auth.logout();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Row(children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const AdaptiveIcon(Icons.logout_rounded,
                              color: Colors.red, size: 20),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Cerrar sesión',
                                    style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15)),
                                const SizedBox(height: 2),
                                Text('Saldrás de tu cuenta en este dispositivo',
                                    style: TextStyle(
                                        color:
                                            Colors.red.withValues(alpha: 0.65),
                                        fontSize: 13)),
                              ]),
                        ),
                        AdaptiveIcon(Icons.chevron_right_rounded,
                            color: Colors.red.withValues(alpha: 0.5), size: 24),
                      ]),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 32),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF00C853).withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/favicon.png',
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Consumer<ThemeProvider>(
                    builder: (context, tp, _) => Text(
                      'Kirux v$_appVersion+$_appBuild · Tema: ${tp.themeKey}',
                      style: TextStyle(
                        color: subtextColor.withValues(alpha: 0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _ThemeSelectorTile extends StatelessWidget {
  final Color textColor, subtextColor, borderColor;
  const _ThemeSelectorTile({
    required this.textColor,
    required this.subtextColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  AdaptiveIcon(Icons.palette_rounded, color: colors.primary, size: 18),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tema de la app',
                  style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
              const SizedBox(height: 2),
              Text('Elige la apariencia visual de Kirux',
                  style: TextStyle(color: subtextColor, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 14),
          Consumer<ThemeProvider>(
            builder: (context, tp, _) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _ThemeChip(
                      key: const ValueKey('chip-light'),
                      label: 'Claro',
                      emoji: '☀️',
                      themeKey: _kLight,
                      selected: tp.themeKey == _kLight,
                      previewBg: AppColors.light.bg,
                      previewSurface: AppColors.light.surface,
                      previewAccent: AppColors.light.primary,
                      previewText: AppColors.light.text,
                      onTap: () => tp.setTheme(_kLight),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-dark'),
                      label: 'Oscuro',
                      emoji: '🌑',
                      themeKey: _kDark,
                      selected: tp.themeKey == _kDark,
                      previewBg: AppColors.dark.bg,
                      previewSurface: AppColors.dark.surface,
                      previewAccent: AppColors.dark.primary,
                      previewText: AppColors.dark.text,
                      onTap: () => tp.setTheme(_kDark),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-midnight'),
                      label: 'Medianoche',
                      emoji: '🌙',
                      themeKey: _kMidnight,
                      selected: tp.themeKey == _kMidnight,
                      previewBg: AppColors.midnight.bg,
                      previewSurface: AppColors.midnight.surface,
                      previewAccent: AppColors.midnight.primary,
                      previewText: AppColors.midnight.text,
                      onTap: () => tp.setTheme(_kMidnight),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-cyberpunk'),
                      label: 'Cyberpunk',
                      emoji: '⚡',
                      themeKey: _kCyberpunk,
                      selected: tp.themeKey == _kCyberpunk,
                      previewBg: AppColors.cyberpunk.bg,
                      previewSurface: AppColors.cyberpunk.surface,
                      previewAccent: AppColors.cyberpunk.primary,
                      previewText: AppColors.cyberpunk.text,
                      onTap: () => tp.setTheme(_kCyberpunk),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-sunset'),
                      label: 'Sunset',
                      emoji: '🌆',
                      themeKey: _kSunset,
                      selected: tp.themeKey == _kSunset,
                      previewBg: AppColors.sunset.bg,
                      previewSurface: AppColors.sunset.surface,
                      previewAccent: AppColors.sunset.primary,
                      previewText: AppColors.sunset.text,
                      onTap: () => tp.setTheme(_kSunset),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-aurora'),
                      label: 'Aurora',
                      emoji: '🌌',
                      themeKey: _kAurora,
                      selected: tp.themeKey == _kAurora,
                      previewBg: AppColors.aurora.bg,
                      previewSurface: AppColors.aurora.surface,
                      previewAccent: AppColors.aurora.primary,
                      previewText: AppColors.aurora.text,
                      onTap: () => tp.setTheme(_kAurora),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-nebula'),
                      label: 'Nebula',
                      emoji: '✨',
                      themeKey: _kNebula,
                      selected: tp.themeKey == _kNebula,
                      previewBg: AppColors.nebula.bg,
                      previewSurface: AppColors.nebula.surface,
                      previewAccent: AppColors.nebula.primary,
                      previewText: AppColors.nebula.text,
                      onTap: () => tp.setTheme(_kNebula),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-spring'),
                      label: 'Primavera',
                      emoji: '🌸',
                      themeKey: _kSpring,
                      selected: tp.themeKey == _kSpring,
                      previewBg: AppColors.spring.bg,
                      previewSurface: AppColors.spring.surface,
                      previewAccent: AppColors.spring.primary,
                      previewText: AppColors.spring.text,
                      onTap: () => tp.setTheme(_kSpring),
                    ),
                    const SizedBox(width: 10),
                    _ThemeChip(
                      key: const ValueKey('chip-autumn'),
                      label: 'Otoño',
                      emoji: '🍂',
                      themeKey: _kAutumn,
                      selected: tp.themeKey == _kAutumn,
                      previewBg: AppColors.autumn.bg,
                      previewSurface: AppColors.autumn.surface,
                      previewAccent: AppColors.autumn.primary,
                      previewText: AppColors.autumn.text,
                      onTap: () => tp.setTheme(_kAutumn),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  final String label, emoji, themeKey;
  final bool selected;
  final Color previewBg, previewSurface, previewAccent, previewText;
  final VoidCallback onTap;

  const _ThemeChip({
    super.key,
    required this.label,
    required this.emoji,
    required this.themeKey,
    required this.selected,
    required this.previewBg,
    required this.previewSurface,
    required this.previewAccent,
    required this.previewText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox(
      width: 98,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: previewBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? previewAccent
                  : colors.border.withValues(alpha: 0.5),
              width: selected ? 2.2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: previewAccent.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(children: [
            Container(
              width: double.infinity,
              height: 38,
              decoration: BoxDecoration(
                color: previewSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: previewAccent.withValues(alpha: 0.2)),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: previewAccent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: previewAccent.withValues(alpha: 0.5),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      width: 24,
                      height: 5,
                      decoration: BoxDecoration(
                        color: previewAccent.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: selected ? previewAccent : colors.subtext,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
            if (selected) ...[
              const SizedBox(height: 4),
              Container(
                width: 18,
                height: 3,
                decoration: BoxDecoration(
                  color: previewAccent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isDark;
  final Color cardBg, borderColor, textColor, subtextColor;
  final List<Widget> children;

  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.isDark,
    required this.cardBg,
    required this.borderColor,
    required this.textColor,
    required this.subtextColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(title,
              style: TextStyle(
                  color: subtextColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2)),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
            boxShadow: colors.cardShadow,
          ),
          child: Column(
              children: List.generate(children.length, (i) {
            return Column(children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                child: children[i],
              ),
              if (i < children.length - 1)
                Divider(
                    height: 1, color: borderColor, indent: 16, endIndent: 16),
            ]);
          })),
        ),
      ],
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark, value;
  final Color textColor, subtextColor;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.textColor,
    required this.subtextColor,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AdaptiveIcon(icon, color: colors.primary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(color: subtextColor, fontSize: 12)),
            ]),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: colors.primary,
            inactiveThumbColor: colors.subtext,
            inactiveTrackColor: colors.border,
            onChanged: onChanged,
          ),
        ]),
      ),
    );
  }
}

class _DropdownTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool isDark;
  final Color textColor, subtextColor;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _DropdownTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.textColor,
    required this.subtextColor,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: AdaptiveIcon(icon, color: colors.primary, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14)),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(color: subtextColor, fontSize: 12)),
          ]),
        ),
        DropdownButton<String>(
          value: value,
          underline: const SizedBox(),
          dropdownColor: colors.cardElevated,
          style: TextStyle(
              color: textColor, fontSize: 13, fontWeight: FontWeight.w600),
          items: items,
          onChanged: onChanged,
        ),
      ]),
    );
  }
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool isDark;
  final Color textColor, subtextColor;
  final VoidCallback onTap;

  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.textColor,
    required this.subtextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AdaptiveIcon(icon, color: colors.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: TextStyle(color: subtextColor, fontSize: 12)),
                    ]),
              ),
              AdaptiveIcon(Icons.chevron_right_rounded, color: subtextColor, size: 22),
            ]),
          ),
        ),
      ),
    );
  }
}
