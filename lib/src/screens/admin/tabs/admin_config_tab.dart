import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/user/user_model.dart';
import '../../../services/api/api_service.dart';
import '../admin_theme.dart';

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
  final _maintenanceMsgCtrl =
      TextEditingController(text: _defaultMaintenanceMsg);
  final _targetVersionCtrl = TextEditingController();
  final _targetCodeCtrl = TextEditingController();
  final _targetChangelogCtrl = TextEditingController();
  final _targetApkUrlCtrl = TextEditingController();
  final _emeraldUserCtrl = TextEditingController();
  final _emeraldAmountCtrl = TextEditingController();
  final _emeraldReasonCtrl = TextEditingController();
  final _emailToCtrl = TextEditingController();
  final _emailSubjectCtrl = TextEditingController();
  final _emailMessageCtrl = TextEditingController();
  String _emailMode = 'single';
  String _emailFrom = 'noreply@kirux.eu';
  DateTime? _scheduledStart;
  DateTime? _scheduledEnd;
  bool _isSavingMaintenance = false;
  bool _isGrantingEmeralds = false;
  bool _isSendingEmail = false;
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
    _emeraldUserCtrl.dispose();
    _emeraldAmountCtrl.dispose();
    _emeraldReasonCtrl.dispose();
    _emailToCtrl.dispose();
    _emailSubjectCtrl.dispose();
    _emailMessageCtrl.dispose();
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
    return fallback != null
        ? Map<String, dynamic>.from(fallback)
        : <String, dynamic>{};
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final settings = await ApiService.getAdminSettings();
      final updateConfig = await ApiService.getAppUpdateConfig();
      if (mounted) {
        setState(() {
          final defaultModules = {
            'spaces': true,
            'clips': true,
            'communities': true,
            'dms': true,
            'feed': true,
            'profile': true,
            'shop': true,
            'badges': true,
            'subscriptions': true,
            'ads': true,
            'password_recovery': true,
            'economy': false,
          };
          _modules = _safeMap(settings['modules'], defaultModules);
          _maintenance = _safeMap(settings['maintenance'], {
            'enabled': false,
            'message': '',
          });
          _security = _safeMap(settings['security'], {
            'password_recovery_enabled': true,
            'force_all_password_reset': false,
            'force_password_reset_at': null,
          });
          if (_security.containsKey('password_recovery_enabled')) {
            _modules['password_recovery'] =
                _security['password_recovery_enabled'] == true;
          }
          final fallbackUpdate = settings['app_update'];
          _appUpdate =
              _safeMap(updateConfig.isNotEmpty ? updateConfig : fallbackUpdate);
          final rawMaintMsg = _maintenance['message']?.toString().trim();
          final effectiveMaintMsg =
              (rawMaintMsg != null && rawMaintMsg.isNotEmpty)
                  ? rawMaintMsg
                  : _defaultMaintenanceMsg;
          _maintenance['message'] = effectiveMaintMsg;
          _maintenanceMsgCtrl.text = effectiveMaintMsg;
          _targetVersionCtrl.text =
              _appUpdate['version']?.toString() ?? '0.3.31';
          _targetCodeCtrl.text =
              (_appUpdate['version_code'] ?? _appUpdate['versionCode'])
                      ?.toString() ??
                  '151';
          _targetChangelogCtrl.text = (_appUpdate['changelog'] is List)
              ? (_appUpdate['changelog'] as List).join('\n')
              : (_appUpdate['changelog']?.toString() ??
                  'Nuevas mejoras de rendimiento y estabilidad.');
          _targetApkUrlCtrl.text =
              (_appUpdate['apk_url']?.toString().isNotEmpty == true)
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
    final p = AdminPalette.of(context);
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Configuración global guardada correctamente'),
          backgroundColor: p.accent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickMaintenanceDateTime({required bool isStart}) async {
    final now = DateTime.now();
    final initial = (isStart ? _scheduledStart : _scheduledEnd) ??
        now.add(Duration(minutes: isStart ? 15 : 75));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _scheduledStart = combined;
      } else {
        _scheduledEnd = combined;
      }
    });
  }

  Future<void> _saveMaintenanceState() async {
    if (_isSavingMaintenance) return;
    final p = AdminPalette.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final enabled = _maintenance['enabled'] == true;
    final msg = _maintenanceMsgCtrl.text.trim().isNotEmpty
        ? _maintenanceMsgCtrl.text.trim()
        : _defaultMaintenanceMsg;

    setState(() {
      _isSavingMaintenance = true;
      _maintenance['message'] = msg;
    });

    try {
      await ApiService.setMaintenanceMode(
        enabled,
        msg,
        scheduledStart: _scheduledStart?.toUtc().toIso8601String(),
        scheduledEnd: _scheduledEnd?.toUtc().toIso8601String(),
      );
      if (enabled) {
        await ApiService.broadcastMaintenanceNotification(msg);
      }
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(enabled
              ? 'Modo mantenimiento activado correctamente'
              : 'Modo mantenimiento desactivado correctamente'),
          backgroundColor: enabled ? p.warning : p.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(
              'Error al guardar mantenimiento: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSavingMaintenance = false);
    }
  }

  Future<void> _grantEmeralds() async {
    if (_isGrantingEmeralds) return;
    final p = AdminPalette.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final identifier = _emeraldUserCtrl.text.trim();
    final amount = int.tryParse(_emeraldAmountCtrl.text.trim());
    final reason = _emeraldReasonCtrl.text.trim();

    if (identifier.isEmpty) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Introduce un @usuario o ID válido'),
        backgroundColor: p.warning,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    if (amount == null || amount == 0) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Introduce una cantidad numérica válida (ej. 500 o -200)'),
        backgroundColor: p.warning,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    setState(() => _isGrantingEmeralds = true);
    try {
      final res = await ApiService.grantEmeralds(
        identifier: identifier,
        amount: amount,
        reason: reason.isEmpty ? null : reason,
      );
      _emeraldAmountCtrl.clear();
      _emeraldReasonCtrl.clear();
      final newBalance = res['balance'] ?? res['newBalance'] ?? res['emeralds'];
      final target = res['username'] ?? identifier;
      final sign = amount > 0 ? '+$amount' : '$amount';
      final feedback = newBalance != null
          ? 'Esmeraldas aplicadas ($sign) a $target · Saldo: $newBalance'
          : 'Esmeraldas aplicadas ($sign) a $target';
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(feedback),
          backgroundColor: p.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(
              'Error: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isGrantingEmeralds = false);
    }
  }

  Future<void> _sendAdminEmail() async {
    if (_isSendingEmail) return;
    final p = AdminPalette.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final isAll = _emailMode == 'all';
    final to = _emailToCtrl.text.trim();
    final subject = _emailSubjectCtrl.text.trim();
    final message = _emailMessageCtrl.text.trim();

    if (!isAll && to.isEmpty) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Introduce un @usuario o correo destinatario'),
        backgroundColor: p.warning,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    if (subject.isEmpty || message.isEmpty) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Completa el asunto y el mensaje del correo'),
        backgroundColor: p.warning,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    if (isAll) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          shape: adminDialogShape(p),
          title: Row(
            children: [
              AdaptiveIcon(Icons.mail_rounded, color: p.info, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Confirmar envío masivo',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Vas a enviar un correo con asunto "$subject" a TODOS los usuarios registrados con email en Kirux. ¿Deseas continuar?',
            style: TextStyle(color: p.subtext, fontSize: 13.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: TextStyle(color: p.subtext)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.info,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Sí, enviar a todos'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isSendingEmail = true);
    try {
      final res = await ApiService.sendAdminEmail(
        mode: _emailMode,
        from: _emailFrom,
        to: isAll ? null : to,
        subject: subject,
        message: message,
      );
      _emailSubjectCtrl.clear();
      _emailMessageCtrl.clear();
      if (!isAll) _emailToCtrl.clear();
      final sentCount = res['sent'] ?? res['count'];
      final okMsg = isAll
          ? (sentCount != null
              ? 'Correo masivo enviado ($sentCount destinatarios)'
              : 'Correo masivo enviado correctamente')
          : 'Correo enviado correctamente a $to';
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(okMsg),
          backgroundColor: p.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(
              'Error al enviar correo: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSendingEmail = false);
    }
  }

  Future<void> _publishUpdate() async {
    final text = _updateCtrl.text.trim();
    if (text.isEmpty || _isPosting) return;
    final p = AdminPalette.of(context);
    setState(() => _isPosting = true);
    try {
      await ApiService.adminPublishUpdate(text);
      _updateCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Novedad oficial publicada'),
          backgroundColor: p.accent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _togglePasswordRecovery(bool enable) async {
    final p = AdminPalette.of(context);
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
            ? 'Recuperación de contraseña activada en toda la plataforma'
            : 'Recuperación de contraseña desactivada en toda la plataforma'),
        backgroundColor: enable ? p.success : p.warning,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _showForceAllPasswordResetDialog() async {
    final p = AdminPalette.of(context);
    final reasonCtrl = TextEditingController(
        text: 'Actualización y política de seguridad obligatoria');
    bool notifyUsers = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          shape: adminDialogShape(p),
          title: Row(
            children: [
              AdaptiveIcon(Icons.warning_rounded, color: p.error, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Forzar cambio global de contraseña',
                  style: TextStyle(
                      color: p.text, fontSize: 16, fontWeight: FontWeight.w700),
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
                    color: p.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: p.error.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    'Esta acción obligará a TODAS las cuentas registradas a cambiar su contraseña para continuar usando la aplicación o iniciar sesión.',
                    style: TextStyle(
                        color: p.error,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Motivo / justificación',
                    style: TextStyle(
                        color: p.subtext,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonCtrl,
                  style: TextStyle(color: p.text, fontSize: 13),
                  decoration: adminInputDecoration(
                    p,
                    hint: 'Ej: Prevención por auditoría de seguridad...',
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: notifyUsers,
                  activeColor: p.accent,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (v) =>
                      setDialogState(() => notifyUsers = v ?? true),
                  title: Text(
                    'Emitir aviso del sistema a todos los usuarios',
                    style: TextStyle(color: p.text, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: TextStyle(color: p.subtext)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Sí, forzar a todos'),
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
          _security['force_password_reset_at'] =
              res['timestamp'] ?? DateTime.now().toIso8601String();
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text(
              'Se ha ordenado el cambio obligatorio de contraseña a todas las cuentas'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);

    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }

    final moduleLabels = <String, List<dynamic>>{
      'feed': ['Feed principal', Icons.home_rounded],
      'dms': ['Mensajes directos (DMs)', Icons.message_rounded],
      'communities': ['Comunidades', Icons.groups_rounded],
      'clips': ['Clips de video', Icons.videocam_rounded],
      'spaces': ['Espacios de voz', Icons.mic_rounded],
      'shop': ['Tienda de ítems', Icons.store_rounded],
      'badges': ['Sistema de insignias', Icons.emoji_events_rounded],
      'profile': ['Perfiles de usuario', Icons.person_rounded],
      'subscriptions': ['Suscripciones y pagos', Icons.star_rounded],
      'ads': ['Sistema de anuncios', Icons.campaign_rounded],
      'password_recovery': ['Recuperación de clave', Icons.lock_reset_rounded],
      'economy': ['Economía y monedas (Kirux Coins)', Icons.monetization_on_rounded],
    };

    final maintenanceOn = _maintenance['enabled'] == true;
    final passRecOn = _security['password_recovery_enabled'] != false;
    final forceUpdateOn = _appUpdate['force_update_alert'] == true ||
        _appUpdate['mandatory'] == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        AdminSectionHeader(
          title: 'Modo mantenimiento',
          icon: Icons.construction_rounded,
          color: p.warning,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Activar mantenimiento global',
                          style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Los Founders y Admins podrán seguir accediendo a la app normalmente.',
                          style: TextStyle(color: p.subtext, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AdminStatusPill(
                    label: maintenanceOn ? 'Activo' : 'Inactivo',
                    color: maintenanceOn ? p.warning : p.success,
                    showDot: true,
                  ),
                  const SizedBox(width: 6),
                  Switch.adaptive(
                    value: maintenanceOn,
                    activeTrackColor: p.warning,
                    onChanged: (v) {
                      setState(() {
                        _maintenance['enabled'] = v;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Mensaje visible para los usuarios',
                style: TextStyle(
                  color: p.subtext,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _maintenanceMsgCtrl,
                maxLines: 2,
                style: TextStyle(color: p.text, fontSize: 13),
                onChanged: (v) => _maintenance['message'] = v,
                decoration: adminInputDecoration(
                  p,
                  hint: 'Motivo visible para los usuarios...',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Programar mantenimiento (opcional)',
                style: TextStyle(
                  color: p.subtext,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AdminFilterPill(
                    label: _scheduledStart == null
                        ? 'Inicio: ahora'
                        : 'Inicio: ${_scheduledStart!.day}/${_scheduledStart!.month} ${_scheduledStart!.hour.toString().padLeft(2, '0')}:${_scheduledStart!.minute.toString().padLeft(2, '0')}',
                    icon: Icons.schedule_rounded,
                    active: _scheduledStart != null,
                    onTap: () => _pickMaintenanceDateTime(isStart: true),
                  ),
                  AdminFilterPill(
                    label: _scheduledEnd == null
                        ? 'Fin: sin definir'
                        : 'Fin: ${_scheduledEnd!.day}/${_scheduledEnd!.month} ${_scheduledEnd!.hour.toString().padLeft(2, '0')}:${_scheduledEnd!.minute.toString().padLeft(2, '0')}',
                    icon: Icons.event_available_rounded,
                    active: _scheduledEnd != null,
                    onTap: () => _pickMaintenanceDateTime(isStart: false),
                  ),
                  if (_scheduledStart != null || _scheduledEnd != null)
                    AdminFilterPill(
                      label: 'Limpiar',
                      icon: Icons.close_rounded,
                      active: false,
                      onTap: () => setState(() {
                        _scheduledStart = null;
                        _scheduledEnd = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      _isSavingMaintenance ? null : _saveMaintenanceState,
                  icon: _isSavingMaintenance
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: maintenanceOn ? Colors.black : p.onAccent,
                          ),
                        )
                      : const AdaptiveIcon(Icons.save_rounded, size: 16),
                  label: Text(
                    _isSavingMaintenance ? 'Guardando...' : 'Guardar estado',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: maintenanceOn ? p.warning : p.accent,
                    foregroundColor:
                        maintenanceOn ? Colors.black : p.onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Añadir esmeraldas',
          icon: Icons.diamond_rounded,
          color: p.success,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Concede o descuenta esmeraldas a cualquier usuario por @usuario o ID.',
                style: TextStyle(color: p.subtext, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _emeraldUserCtrl,
                      style: TextStyle(color: p.text, fontSize: 13),
                      decoration: adminInputDecoration(
                        p,
                        hint: '@usuario o ID',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _emeraldAmountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      style: TextStyle(color: p.text, fontSize: 13),
                      decoration: adminInputDecoration(
                        p,
                        hint: '500 / -200',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emeraldReasonCtrl,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: adminInputDecoration(
                  p,
                  hint: 'Motivo (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isGrantingEmeralds ? null : _grantEmeralds,
                  icon: _isGrantingEmeralds
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const AdaptiveIcon(Icons.diamond_rounded, size: 16),
                  label: Text(
                    _isGrantingEmeralds
                        ? 'Aplicando...'
                        : 'Aplicar esmeraldas',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Enviar correo',
          icon: Icons.mail_outline_rounded,
          color: p.info,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AdminFilterPill(
                    label: 'Usuario / Correo específico',
                    icon: Icons.person_outline_rounded,
                    active: _emailMode == 'single',
                    onTap: () => setState(() => _emailMode = 'single'),
                  ),
                  AdminFilterPill(
                    label: 'Todos los usuarios',
                    icon: Icons.groups_outlined,
                    active: _emailMode == 'all',
                    onTap: () => setState(() => _emailMode = 'all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AdminFilterPill(
                    label: 'noreply@kirux.eu',
                    icon: Icons.mail_outline_rounded,
                    active: _emailFrom == 'noreply@kirux.eu',
                    onTap: () => setState(() => _emailFrom = 'noreply@kirux.eu'),
                  ),
                  AdminFilterPill(
                    label: 'soporte@kirux.eu',
                    icon: Icons.support_agent_rounded,
                    active: _emailFrom == 'soporte@kirux.eu',
                    onTap: () => setState(() => _emailFrom = 'soporte@kirux.eu'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_emailMode == 'single') ...[
                TextField(
                  controller: _emailToCtrl,
                  style: TextStyle(color: p.text, fontSize: 13),
                  decoration: adminInputDecoration(
                    p,
                    hint: 'Destinatario (@usuario o correo@ejemplo.com)',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _emailSubjectCtrl,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: adminInputDecoration(
                  p,
                  hint: 'Asunto del correo',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailMessageCtrl,
                maxLines: 4,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: adminInputDecoration(
                  p,
                  hint: 'Escribe el mensaje del correo...',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSendingEmail ? null : _sendAdminEmail,
                  icon: _isSendingEmail
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const AdaptiveIcon(Icons.send_rounded, size: 16),
                  label: Text(
                    _isSendingEmail
                        ? 'Enviando...'
                        : (_emailMode == 'all'
                            ? 'Enviar correo a todos'
                            : 'Enviar correo'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.info,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Módulos y funciones globales',
          icon: Icons.toggle_on_rounded,
          color: p.accent,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: moduleLabels.entries.map((e) {
              final isLast = e.key == moduleLabels.keys.last;
              final label = e.value[0] as String;
              final icon = e.value[1] as IconData;
              final isEnabled = _modules[e.key] == true;

              return Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: p.surfaceSubtle,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Center(
                            child: AdaptiveIcon(
                              icon,
                              color: isEnabled ? p.accent : p.muted,
                              size: 17,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: p.text,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AdminStatusPill(
                          label: isEnabled ? 'Activo' : 'Off',
                          color: isEnabled ? p.success : p.muted,
                        ),
                        const SizedBox(width: 6),
                        Switch.adaptive(
                          value: isEnabled,
                          activeTrackColor: p.accent,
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
                                  content: Text(v
                                      ? 'Módulo "$label" activado'
                                      : 'Módulo "$label" desactivado'),
                                  backgroundColor: v ? p.success : p.warning,
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                ));
                              }
                            } catch (err) {
                              if (mounted) {
                                setState(() => _modules[e.key] = !v);
                                messenger.showSnackBar(SnackBar(
                                  content:
                                      Text('Error guardando módulo: $err'),
                                  backgroundColor: p.error,
                                  duration: const Duration(seconds: 3),
                                  behavior: SnackBarBehavior.floating,
                                ));
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    Divider(
                        color: p.divider, height: 1, indent: 60, endIndent: 14),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Seguridad y contraseñas',
          icon: Icons.shield_outlined,
          color: p.purple,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.purple.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: AdaptiveIcon(Icons.lock_reset_rounded,
                          color: p.purple, size: 19),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Recuperar contraseña',
                                style: TextStyle(
                                  color: p.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AdminStatusPill(
                              label: passRecOn ? 'Activo' : 'Off',
                              color: passRecOn ? p.success : p.error,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Permite o bloquea el acceso al flujo de recuperación en login.',
                          style: TextStyle(color: p.subtext, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: passRecOn,
                    activeTrackColor: p.accent,
                    onChanged: (v) => _togglePasswordRecovery(v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _togglePasswordRecovery(true),
                      icon: AdaptiveIcon(Icons.check_circle_outline_rounded,
                          size: 15, color: p.success),
                      label: Text('Activar',
                          style: TextStyle(
                              color: p.success, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: p.success.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _togglePasswordRecovery(false),
                      icon: AdaptiveIcon(Icons.block_rounded,
                          size: 15, color: p.error),
                      label: Text('Desactivar',
                          style: TextStyle(
                              color: p.error, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.error.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: p.divider, height: 1),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: AdaptiveIcon(Icons.key_rounded,
                          color: p.error, size: 19),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Exigir nueva contraseña a todos',
                          style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Obliga a todas las cuentas registradas a cambiar su contraseña en su próximo inicio de sesión.',
                          style: TextStyle(color: p.subtext, fontSize: 12),
                        ),
                        if (_security['force_all_password_reset'] == true &&
                            _security['force_password_reset_at'] != null) ...[
                          const SizedBox(height: 8),
                          AdminStatusPill(
                            label:
                                'Orden activa desde: ${_security['force_password_reset_at']}',
                            color: p.warning,
                            icon: Icons.warning_amber_rounded,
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
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _showForceAllPasswordResetDialog,
                  icon: const AdaptiveIcon(Icons.lock_person_rounded, size: 17),
                  label: const Text(
                    'Forzar cambio de contraseña global',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Aviso forzado de actualización',
          icon: Icons.system_update_rounded,
          color: p.info,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Modal de update obligatorio',
                          style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Avisa a todos los clientes de una nueva versión disponible.',
                          style: TextStyle(color: p.subtext, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AdminStatusPill(
                    label: forceUpdateOn ? 'Activo' : 'Off',
                    color: forceUpdateOn ? p.info : p.muted,
                  ),
                  const SizedBox(width: 6),
                  Switch.adaptive(
                    value: forceUpdateOn,
                    activeTrackColor: p.accent,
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
                            content: Text(v
                                ? 'Modal de actualización forzada activado'
                                : 'Modal de actualización forzada desactivado'),
                            backgroundColor: v ? p.info : p.success,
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
                            backgroundColor: p.error,
                            behavior: SnackBarBehavior.floating,
                          ));
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Versión (SemVer)',
                            style: TextStyle(
                                color: p.subtext,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _targetVersionCtrl,
                          style: TextStyle(color: p.text, fontSize: 13),
                          decoration:
                              adminInputDecoration(p, hint: 'Ej: 0.3.6'),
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
                        Text('Build',
                            style: TextStyle(
                                color: p.subtext,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _targetCodeCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: p.text, fontSize: 13),
                          decoration: adminInputDecoration(p, hint: 'Ej: 20'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('URL de descarga directa del APK',
                  style: TextStyle(
                      color: p.subtext,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _targetApkUrlCtrl,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: adminInputDecoration(
                  p,
                  hint:
                      'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
                ),
              ),
              const SizedBox(height: 12),
              Text('Notas de la versión',
                  style: TextStyle(
                      color: p.subtext,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _targetChangelogCtrl,
                maxLines: 3,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: adminInputDecoration(
                  p,
                  hint: 'Novedades de la actualización...',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ver = _targetVersionCtrl.text.trim();
                    await ApiService.adminBroadcastSystemNotification(
                      type: 'update',
                      title: '🚀 Kirux — Nueva Actualización v$ver',
                      message:
                          '¡Hay una nueva actualización disponible de Kirux (v$ver)!',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                              'Notificación masiva de actualización emitida'),
                          backgroundColor: p.accent,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  icon: AdaptiveIcon(Icons.rocket_launch_rounded,
                      size: 16, color: p.accent),
                  label: Text(
                    'Notificar actualización a todos los usuarios',
                    style: TextStyle(
                        color: p.accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: p.accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminSectionHeader(
          title: 'Publicar novedad o comunicado',
          icon: Icons.campaign_rounded,
          color: p.info,
        ),
        const SizedBox(height: 10),
        AdminCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _updateCtrl,
                maxLines: 3,
                style: TextStyle(color: p.text, fontSize: 13.5),
                decoration: adminInputDecoration(
                  p,
                  hint:
                      '¿Qué novedades oficiales deseas publicar o anunciar a los usuarios?',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isPosting ? null : _publishUpdate,
                      icon: _isPosting
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : AdaptiveIcon(Icons.send_rounded,
                              size: 16, color: p.text),
                      label: Text(
                        _isPosting ? 'Publicando...' : 'Publicar en Feed',
                        style: TextStyle(
                            color: p.text,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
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
                                    SnackBar(
                                      content: const Text(
                                          'Comunicado masivo emitido a todos los usuarios'),
                                      backgroundColor: p.purple,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _isPosting = false);
                                }
                              }
                            },
                      icon: const AdaptiveIcon(Icons.campaign_rounded, size: 17),
                      label: const Text('Emitir aviso',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.purple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _isSaving ? null : _save,
          icon: _isSaving
              ? SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: p.onAccent),
                )
              : const AdaptiveIcon(Icons.save_rounded, size: 18),
          label: Text(
            _isSaving ? 'Guardando...' : 'Guardar ajustes de configuración',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: p.onAccent,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          ),
        ),
      ],
    );
  }
}
