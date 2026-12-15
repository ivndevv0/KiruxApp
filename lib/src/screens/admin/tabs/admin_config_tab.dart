import '../admin_theme.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/user/user_model.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';

const _border = Color(0xFF26354A);

const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

class AdminConfigTab extends StatefulWidget {
  final StaffRole role;
  const AdminConfigTab({super.key, required this.role});

  @override
  State<AdminConfigTab> createState() => _ConfigTabState();
}

class _ConfigTabState extends State<AdminConfigTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const String _defaultMaintenanceMsg =
      'Kirux se encuentra actualmente en mantenimiento técnico programado. Estaremos de vuelta muy pronto.';

  Map<String, dynamic> _modules = {};
  Map<String, dynamic> _maintenance = {};
  Map<String, dynamic> _appUpdate = {};
  Map<String, dynamic> _security = {};
  bool _isLoading = true;
  bool _isSaving = false;
  final _updateCtrl = TextEditingController();
  final _maintenanceMsgCtrl = TextEditingController(text: _defaultMaintenanceMsg);
  final _targetVersionCtrl = TextEditingController();
  final _targetCodeCtrl = TextEditingController();
  final _targetChangelogCtrl = TextEditingController();
  final _targetApkUrlCtrl = TextEditingController();
  bool _isPosting = false;


  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _updateCtrl.dispose();
    _maintenanceMsgCtrl.dispose();
    _targetVersionCtrl.dispose();
    _targetCodeCtrl.dispose();
    _targetChangelogCtrl.dispose();
    _targetApkUrlCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> _safeMap(dynamic val, [Map<String, dynamic>? fallback]) {
    if (val is Map) {
      return Map<String, dynamic>.from(val);
    }
    if (val is String && val.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(val);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return fallback != null ? Map<String, dynamic>.from(fallback) : <String, dynamic>{};
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final settings = await ApiService.getAdminSettings();
      final updateConfig = await ApiService.getAppUpdateConfig();
      if (mounted) {
        setState(() {
          final defaultModules = {
            'spaces': true, 'clips': true, 'communities': true,
            'dms': true, 'feed': true, 'profile': true,
            'shop': true, 'badges': true, 'subscriptions': true, 'ads': true,
            'password_recovery': true,
            'economy': false,
          };
          _modules = _safeMap(settings['modules'], defaultModules);
          _maintenance = _safeMap(settings['maintenance'], {
            'enabled': false, 'message': '',
          });
          _security = _safeMap(settings['security'], {
            'password_recovery_enabled': true,
            'force_all_password_reset': false,
            'force_password_reset_at': null,
          });
          if (_security.containsKey('password_recovery_enabled')) {
            _modules['password_recovery'] = _security['password_recovery_enabled'] == true;
          }
          final fallbackUpdate = settings['app_update'];
          _appUpdate = _safeMap(updateConfig.isNotEmpty ? updateConfig : fallbackUpdate);
          final rawMaintMsg = _maintenance['message']?.toString().trim();
          final effectiveMaintMsg = (rawMaintMsg != null && rawMaintMsg.isNotEmpty)
              ? rawMaintMsg
              : _defaultMaintenanceMsg;
          _maintenance['message'] = effectiveMaintMsg;
          _maintenanceMsgCtrl.text = effectiveMaintMsg;
          _targetVersionCtrl.text = _appUpdate['version']?.toString() ?? '0.3.31';
          _targetCodeCtrl.text = (_appUpdate['version_code'] ?? _appUpdate['versionCode'])?.toString() ?? '151';
          _targetChangelogCtrl.text = (_appUpdate['changelog'] is List)
              ? (_appUpdate['changelog'] as List).join('\n')
              : (_appUpdate['changelog']?.toString() ?? 'Nuevas mejoras de rendimiento y estabilidad.');
          _targetApkUrlCtrl.text = (_appUpdate['apk_url']?.toString().isNotEmpty == true)
              ? _appUpdate['apk_url'].toString()
              : (_appUpdate['apkUrl']?.toString().isNotEmpty == true
                  ? _appUpdate['apkUrl'].toString()
                  : 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk');
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[AdminScreen] Error en _load config: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final msg = _maintenanceMsgCtrl.text.trim();
    _maintenance['message'] = msg.isNotEmpty ? msg : _defaultMaintenanceMsg;
    
    final verText = _targetVersionCtrl.text.trim();

    String cleanVer = verText;
    int code = int.tryParse(_targetCodeCtrl.text.trim()) ?? 0;
    if (cleanVer.contains('+')) {
      final parts = cleanVer.split('+');
      cleanVer = parts[0].trim();
      if (code == 0 && parts.length > 1) {
        code = int.tryParse(parts[1].trim()) ?? 0;
      }
    }

    _appUpdate['version'] = cleanVer.isNotEmpty ? cleanVer : '0.3.31';
    _appUpdate['version_code'] = code > 0 ? code : 151;
    _appUpdate['versionCode'] = code > 0 ? code : 151;
    _appUpdate['apk_url'] = _targetApkUrlCtrl.text.trim().isNotEmpty
        ? _targetApkUrlCtrl.text.trim()
        : 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk';
    _appUpdate['changelog'] = _targetChangelogCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    setState(() => _isSaving = true);
    try {
      final payload = {
        'modules': _modules,
        'maintenance': _maintenance,
        'app_update': _appUpdate,
        'security': _security,
      };
      await ApiService.saveAdminSettings(payload);
      await ApiService.saveAppUpdateConfig(_appUpdate);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Configuración global guardada correctamente ✅'),
                backgroundColor: AppTheme.primaryColor,
                behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _publishUpdate() async {
    final text = _updateCtrl.text.trim();
    if (text.isEmpty || _isPosting) return;
    setState(() => _isPosting = true);
    try {
      await ApiService.adminPublishUpdate(text);
      _updateCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Novedad oficial publicada 🎉'),
                backgroundColor: AppTheme.primaryColor,
                behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _togglePasswordRecovery(bool enable) async {
    setState(() {
      _security['password_recovery_enabled'] = enable;
      _modules['password_recovery'] = enable;
    });
    final payload = {
      'modules': _modules,
      'maintenance': _maintenance,
      'app_update': _appUpdate,
      'security': _security,
    };
    await ApiService.saveAdminSettings(payload);
    await ApiService.setPasswordRecoveryEnabled(enable);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(enable
            ? 'Recuperación de contraseña ACTIVADA en toda la plataforma ✅'
            : 'Recuperación de contraseña DESACTIVADA en toda la plataforma 🔒'),
        backgroundColor: enable ? Colors.green : Colors.deepOrange,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _showForceAllPasswordResetDialog() async {
    final reasonCtrl = TextEditingController(text: 'Actualización y política de seguridad obligatoria');
    bool notifyUsers = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              AdaptiveIcon(Icons.warning_rounded, color: Colors.redAccent, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Forzar cambio global de contraseña',
                  style: TextStyle(color: _text, fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                  ),
                  child: const Text(
                    '⚠️ Esta acción obligará a TODAS las cuentas registradas a cambiar su contraseña para continuar usando la aplicación o iniciar sesión.',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Motivo / Justificación:', style: TextStyle(color: _sub, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonCtrl,
                  style: const TextStyle(color: _text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Ej: Prevención por auditoría de seguridad...',
                    hintStyle: const TextStyle(color: _sub),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.2),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Checkbox(
                      value: notifyUsers,
                      activeColor: AppTheme.primaryColor,
                      onChanged: (v) => setDialogState(() => notifyUsers = v ?? true),
                    ),
                    const Expanded(
                      child: Text(
                        'Emitir aviso del sistema a todos los usuarios',
                        style: TextStyle(color: _text, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar', style: TextStyle(color: _sub)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Sí, Forzar a Todos'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      setState(() => _isSaving = true);
      final res = await ApiService.adminForceAllUsersPasswordReset(
        reason: reasonCtrl.text.trim(),
        notifyUsers: notifyUsers,
      );
      if (mounted) {
        setState(() {
          _isSaving = false;
          _security['force_all_password_reset'] = true;
          _security['force_password_reset_at'] = res['timestamp'] ?? DateTime.now().toIso8601String();
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('¡Se ha ordenado el cambio obligatorio de contraseña a todas las cuentas! 🔐'),
          backgroundColor: Color(0xFFE11D48),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
    }

    final moduleLabels = <String, List<dynamic>>{
      'feed': ['Feed Principal', Icons.home_rounded],
      'dms': ['Mensajes directos (DMs)', Icons.message_rounded],
      'communities': ['Comunidades', Icons.groups_rounded],
      'clips': ['Clips de video', Icons.videocam_rounded],
      'spaces': ['Espacios de voz', Icons.mic_rounded],
      'shop': ['Tienda de ítems', Icons.store_rounded],
      'badges': ['Sistema de insignias', Icons.emoji_events_rounded],
      'profile': ['Perfiles de usuario', Icons.person_rounded],
      'subscriptions': ['Suscripciones y Pagos', Icons.star_rounded],
      'ads': ['Sistema de Anuncios', Icons.campaign_rounded],
      'password_recovery': ['Recuperación de Clave', Icons.lock_reset_rounded],
      'economy': ['Economía y Monedas (Kirux Coins)', Icons.monetization_on_rounded],
    };

    return ListView(padding: const EdgeInsets.all(16), children: [
      const AdminSectionHeader(
          title: 'Modo Mantenimiento', icon: Icons.construction_rounded, color: Colors.orangeAccent),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Text('Activar mantenimiento global', style: TextStyle(color: _text, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: (_maintenance['enabled'] == true)
                    ? Colors.orange.withValues(alpha: 0.2)
                    : Colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (_maintenance['enabled'] == true)
                      ? Colors.orangeAccent
                      : Colors.green.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                (_maintenance['enabled'] == true) ? 'ACTIVO' : 'DESACTIVADO',
                style: TextStyle(
                  color: (_maintenance['enabled'] == true) ? Colors.orangeAccent : Colors.green,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Switch(
                value: _maintenance['enabled'] == true,
                activeThumbColor: Colors.orangeAccent,
                activeTrackColor: Colors.orangeAccent.withValues(alpha: 0.5),
                onChanged: (v) async {
                  final messenger = ScaffoldMessenger.of(context);
                  final msg = _maintenanceMsgCtrl.text.trim().isNotEmpty
                      ? _maintenanceMsgCtrl.text.trim()
                      : _defaultMaintenanceMsg;
                  setState(() {
                    _maintenance['enabled'] = v;
                    _maintenance['message'] = msg;
                  });
                  try {
                    await ApiService.saveAdminSettings({
                      'modules': _modules,
                      'maintenance': _maintenance,
                      'app_update': _appUpdate,
                      'security': _security,
                    });
                    if (v) {
                      await ApiService.broadcastMaintenanceNotification(msg);
                    }
                    if (mounted) {
                      messenger.showSnackBar(SnackBar(
                        content: Text(v
                            ? 'Mantenimiento global ACTIVADO y notificación enviada ⚠️'
                            : 'Mantenimiento global DESACTIVADO ✅'),
                        backgroundColor: v ? Colors.orange : Colors.green,
                        duration: const Duration(seconds: 3),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _maintenance['enabled'] = !v);
                      messenger.showSnackBar(SnackBar(
                        content: Text('Error al guardar mantenimiento: $e'),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 4),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  }
                }),
          ]),
          const SizedBox(height: 12),
          const Text(
            'Mensaje de aviso (se enviará automáticamente a los usuarios al activar):',
            style: TextStyle(color: _sub, fontSize: 12),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _maintenanceMsgCtrl,
            maxLines: 2,
            style: const TextStyle(color: _text, fontSize: 13),
            onChanged: (v) => _maintenance['message'] = v,
            decoration: InputDecoration(
                hintText: 'Mensaje visible para los usuarios...',
                hintStyle: const TextStyle(color: _sub),
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _border)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _border)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Colors.orangeAccent))),
          ),
        ]),
      ),
      const SizedBox(height: 20),

      const AdminSectionHeader(
          title: 'Módulos y Funciones Globales', icon: Icons.toggle_on_rounded, color: AppTheme.primaryColor),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border)),
        child: Column(
            children: moduleLabels.entries.map((e) {
          final isLast = e.key == moduleLabels.keys.last;
          final label = e.value[0] as String;
          final icon = e.value[1] as IconData;
          final isEnabled = _modules[e.key] == true;

          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                Container(width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10)),
                  child: AdaptiveIcon(icon, color: AppTheme.primaryColor, size: 18)),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: const TextStyle(color: _text, fontWeight: FontWeight.w600, fontSize: 13))),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isEnabled ? Colors.green.withValues(alpha: 0.15) : Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isEnabled ? Colors.green.withValues(alpha: 0.4) : Colors.red.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    isEnabled ? 'ACTIVO' : 'DESACTIVADO',
                    style: TextStyle(
                      color: isEnabled ? Colors.green : Colors.redAccent,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Switch(
                    value: isEnabled,
                    activeThumbColor: AppTheme.primaryColor,
                    activeTrackColor: AppTheme.primaryColor.withValues(alpha: 0.5),
                    onChanged: (v) async {
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _modules[e.key] = v);
                      try {
                        await ApiService.saveAdminSettings({
                          'modules': _modules,
                          'maintenance': _maintenance,
                          'app_update': _appUpdate,
                          'security': _security,
                        });
                        if (mounted) {
                          messenger.showSnackBar(SnackBar(
                            content: Text(v ? 'Módulo "$label" ACTIVADO ✅' : 'Módulo "$label" DESACTIVADO ⏸️'),
                            backgroundColor: v ? Colors.green : Colors.orange,
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ));
                        }
                      } catch (err) {
                        if (mounted) {
                          setState(() => _modules[e.key] = !v);
                          messenger.showSnackBar(SnackBar(
                            content: Text('Error guardando módulo: $err'),
                            backgroundColor: Colors.red,
                            duration: const Duration(seconds: 3),
                            behavior: SnackBarBehavior.floating,
                          ));
                        }
                      }
                    }),
              ]),
            ),
            if (!isLast) const Divider(color: _border, height: 1, indent: 16, endIndent: 16),
          ]);
        }).toList()),
      ),
      const SizedBox(height: 20),

      const AdminSectionHeader(
          title: 'Seguridad y Contraseñas de Usuarios',
          icon: Icons.shield_rounded,
          color: Color(0xFF6366F1)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const AdaptiveIcon(Icons.lock_reset_rounded, color: Color(0xFF6366F1), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Recuperar Contraseña',
                            style: TextStyle(color: _text, fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: (_security['password_recovery_enabled'] != false)
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.red.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: (_security['password_recovery_enabled'] != false)
                                    ? Colors.green.withValues(alpha: 0.4)
                                    : Colors.red.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              (_security['password_recovery_enabled'] != false) ? 'ACTIVADO' : 'DESACTIVADO',
                              style: TextStyle(
                                color: (_security['password_recovery_enabled'] != false) ? Colors.green : Colors.redAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Permite o bloquea el acceso al flujo de recuperación de clave en login.',
                        style: TextStyle(color: _sub, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _security['password_recovery_enabled'] != false,
                  activeThumbColor: const Color(0xFF6366F1),
                  onChanged: (v) => _togglePasswordRecovery(v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _togglePasswordRecovery(true),
                    icon: const AdaptiveIcon(Icons.check_circle_rounded, size: 16),
                    label: const Text('Activar Recuperación'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (_security['password_recovery_enabled'] != false)
                          ? Colors.green.shade700
                          : Colors.green.withValues(alpha: 0.2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _togglePasswordRecovery(false),
                    icon: const AdaptiveIcon(Icons.block_rounded, size: 16),
                    label: const Text('Desactivar'),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: (_security['password_recovery_enabled'] == false)
                            ? Colors.redAccent
                            : Colors.red.withValues(alpha: 0.4),
                      ),
                      foregroundColor: Colors.redAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(color: _border),
            ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const AdaptiveIcon(Icons.key_rounded, color: Color(0xFFE11D48), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Exigir Nueva Contraseña a Todos',
                        style: TextStyle(color: _text, fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Obliga a todas las cuentas registradas a cambiar su contraseña en su próximo inicio de sesión.',
                        style: TextStyle(color: _sub, fontSize: 12),
                      ),
                      if (_security['force_all_password_reset'] == true && _security['force_password_reset_at'] != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            '⚠️ Orden activa desde: ${_security['force_password_reset_at']}',
                            style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _showForceAllPasswordResetDialog,
                icon: const AdaptiveIcon(Icons.lock_person_rounded, size: 18),
                label: const Text(
                  'Hacer que todas las cuentas cambien su contraseña',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),

      const AdminSectionHeader(
          title: 'Aviso Forzado de Actualización',
          icon: Icons.system_update_rounded,
          color: Colors.cyanAccent),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mostrar modal de update obligatorio',
                      style: TextStyle(color: _text, fontWeight: FontWeight.w700)),
                  SizedBox(height: 2),
                  Text('Avisa a todos los clientes de una nueva versión disponible',
                      style: TextStyle(color: _sub, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: (_appUpdate['force_update_alert'] == true || _appUpdate['mandatory'] == true)
                    ? Colors.cyanAccent.withValues(alpha: 0.18)
                    : Colors.grey.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (_appUpdate['force_update_alert'] == true || _appUpdate['mandatory'] == true)
                      ? Colors.cyanAccent
                      : Colors.grey.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                (_appUpdate['force_update_alert'] == true || _appUpdate['mandatory'] == true)
                    ? 'ACTIVO'
                    : 'DESACTIVADO',
                style: TextStyle(
                  color: (_appUpdate['force_update_alert'] == true || _appUpdate['mandatory'] == true)
                      ? Colors.cyanAccent
                      : Colors.grey,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Switch(
                value: _appUpdate['force_update_alert'] == true || _appUpdate['mandatory'] == true,
                activeThumbColor: Colors.cyanAccent,
                activeTrackColor: Colors.cyanAccent.withValues(alpha: 0.5),
                onChanged: (v) async {
                  final messenger = ScaffoldMessenger.of(context);
                  setState(() {
                    _appUpdate['force_update_alert'] = v;
                    _appUpdate['mandatory'] = v;
                  });
                  try {
                    await ApiService.saveAdminSettings({
                      'modules': _modules,
                      'maintenance': _maintenance,
                      'app_update': _appUpdate,
                      'security': _security,
                    });
                    await ApiService.saveAppUpdateConfig(_appUpdate);
                    if (mounted) {
                      messenger.showSnackBar(SnackBar(
                        content: Text(v ? 'Modal de actualización forzada ACTIVADO ⚠️' : 'Modal de actualización forzada DESACTIVADO ✅'),
                        backgroundColor: v ? Colors.cyan.shade700 : Colors.green,
                        duration: const Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _appUpdate['force_update_alert'] = !v;
                        _appUpdate['mandatory'] = !v;
                      });
                      messenger.showSnackBar(SnackBar(
                        content: Text('Error al guardar: $e'),
                        backgroundColor: Colors.red,
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  }
                }),
          ]),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Versión (SemVer)', style: TextStyle(color: _sub, fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _targetVersionCtrl,
                      style: const TextStyle(color: _text, fontSize: 13),
                      decoration: InputDecoration(
                          hintText: 'Ej: 0.3.6',
                          hintStyle: const TextStyle(color: _sub),
                          filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border))),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Version Code (Build)', style: TextStyle(color: _sub, fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _targetCodeCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: _text, fontSize: 13),
                      decoration: InputDecoration(
                          hintText: 'Ej: 20',
                          hintStyle: const TextStyle(color: _sub),
                          filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border))),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('URL de descarga directa del APK', style: TextStyle(color: _sub, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _targetApkUrlCtrl,
            style: const TextStyle(color: _text, fontSize: 13),
            decoration: InputDecoration(
                hintText: 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border))),
          ),
          const SizedBox(height: 12),
          const Text('Notas de la versión', style: TextStyle(color: _sub, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _targetChangelogCtrl,
            maxLines: 3,
            style: const TextStyle(color: _text, fontSize: 13),
            decoration: InputDecoration(
                hintText: 'Novedades de la actualización...',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border))),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final ver = _targetVersionCtrl.text.trim();
              await ApiService.adminBroadcastSystemNotification(
                type: 'update',
                title: '🚀 Kirux — Nueva Actualización v$ver',
                message: '¡Hay una nueva actualización disponible de Kirux (v$ver)!',
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Notificación masiva de actualización emitida 🚀'),
                    backgroundColor: AppTheme.primaryColor,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            icon: const AdaptiveIcon(Icons.rocket_launch_rounded, size: 16, color: AppTheme.primaryColor),
            label: const Text('Notificar actualización a todos los usuarios', style: TextStyle(color: AppTheme.primaryColor, fontSize: 12)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.primaryColor),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 20),

      const AdminSectionHeader(
          title: 'Publicar Novedad o Comunicado Oficial', icon: Icons.campaign_rounded, color: Color(0xFF007AFF)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _updateCtrl,
            maxLines: 3,
            style: const TextStyle(color: _text, fontSize: 13),
            decoration: InputDecoration(
                hintText: '¿Qué novedades oficiales deseas publicar o anunciar a los usuarios?',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border))),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isPosting ? null : _publishUpdate,
                  icon: _isPosting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const AdaptiveIcon(Icons.send_rounded, size: 18),
                  label: Text(_isPosting ? 'Publicando...' : 'Publicar en Feed'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF), foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isPosting
                      ? null
                      : () async {
                          final text = _updateCtrl.text.trim();
                          if (text.isEmpty) return;
                          setState(() => _isPosting = true);
                          try {
                            await ApiService.adminBroadcastAnnouncement(
                              title: '📢 Comunicado Oficial de Kirux',
                              message: text,
                            );
                            _updateCtrl.clear();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Comunicado masivo emitido a todos los usuarios 📢'),
                                  backgroundColor: Color(0xFF7C4DFF),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _isPosting = false);
                          }
                        },
                  icon: const AdaptiveIcon(Icons.campaign_rounded, size: 18),
                  label: const Text('Emitir Aviso'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C4DFF), foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
              ),
            ],
          ),
        ]),
      ),
      const SizedBox(height: 24),

      ElevatedButton.icon(
          onPressed: _isSaving ? null : _save,
          icon: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const AdaptiveIcon(Icons.save_rounded),
          label: Text(_isSaving ? 'Guardando...' : 'Guardar Ajustes de Configuración'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor, foregroundColor: const Color(0xFF07140B),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
      const SizedBox(height: 24),
    ]);
  }
}
