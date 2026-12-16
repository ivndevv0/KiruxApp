import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../models/user/user_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../widgets/dialogs/profile_media_cropper_dialog.dart';
import 'badges_screen.dart';

class EditProfileScreen extends StatefulWidget {
  final UserModel user;
  const EditProfileScreen({super.key, required this.user});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final ValueNotifier<int> _previewRevision = ValueNotifier<int>(0);
  late TextEditingController _nameCtrl;
  late TextEditingController _userCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _bioCtrl;
  late TextEditingController _websiteCtrl;

  Uint8List? _avatarBytes;
  Uint8List? _bannerBytes;
  bool _removeBannerRequested = false;
  bool _isSaving = false;
  bool _hasChanges = false;
  bool _isDiscarding = false;
  bool _restoringDraft = false;
  bool _editedBeforeDraftRestore = false;
  bool _draftRestored = false;
  Timer? _draftTimer;
  dio.CancelToken? _uploadCancelToken;
  double? _uploadProgress;
  String? _uploadLabel;

  late bool _accountPrivate;
  late bool _showOnline;
  late bool _showBirthDate;
  late bool _allowTagging;
  late String _dmPrivacy;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _nameCtrl = TextEditingController(text: u.fullName)..addListener(_mark);
    _userCtrl = TextEditingController(text: u.username)..addListener(_mark);
    final initialEmail = (u.email ?? '').trim();
    final isFakeInternal = initialEmail.toLowerCase().endsWith('@kirux.eu') ||
        initialEmail.toLowerCase().endsWith('@kirux.internal') ||
        initialEmail.toLowerCase().endsWith('@test.kirux.eu');
    _emailCtrl =
        TextEditingController(text: isFakeInternal ? '' : initialEmail);
    _phoneCtrl = TextEditingController(text: u.phone ?? '')..addListener(_mark);
    _bioCtrl = TextEditingController(text: u.bio ?? '')..addListener(_mark);
    _websiteCtrl = TextEditingController(text: u.website ?? '')
      ..addListener(_mark);
    _accountPrivate = u.accountPrivate;
    _showOnline = u.showOnline;
    _showBirthDate = u.showBirthDate;
    _allowTagging = u.allowTagging;
    _dmPrivacy = u.dmPrivacy;
    unawaited(_restoreDraft());
  }

  String get _draftKey => 'kirux_profile_draft_${widget.user.id}';

  void _mark() {
    if (_restoringDraft) return;
    _editedBeforeDraftRestore = true;
    _previewRevision.value++;
    if (mounted) setState(() => _hasChanges = true);
    _scheduleDraftSave();
  }

  void _scheduleDraftSave() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 450), _persistDraft);
  }

  Future<void> _persistDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _draftKey,
          jsonEncode({
            'full_name': _nameCtrl.text,
            'username': _userCtrl.text,
            'bio': _bioCtrl.text,
            'website': _websiteCtrl.text,
            'account_private': _accountPrivate,
            'show_online': _showOnline,
            'show_birth_date': _showBirthDate,
            'allow_tagging': _allowTagging,
            'dm_privacy': _dmPrivacy,
            'saved_at': DateTime.now().toIso8601String(),
          }));
    } catch (_) {}
  }

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty || _editedBeforeDraftRestore) return;
      final draft = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _restoringDraft = true;
      _nameCtrl.text = draft['full_name']?.toString() ?? _nameCtrl.text;
      _userCtrl.text = draft['username']?.toString() ?? _userCtrl.text;
      _bioCtrl.text = draft['bio']?.toString() ?? _bioCtrl.text;
      _websiteCtrl.text = draft['website']?.toString() ?? _websiteCtrl.text;
      if (draft['account_private'] is bool) {
        _accountPrivate = draft['account_private'] as bool;
      }
      if (draft['show_online'] is bool) {
        _showOnline = draft['show_online'] as bool;
      }
      if (draft['show_birth_date'] is bool) {
        _showBirthDate = draft['show_birth_date'] as bool;
      }
      if (draft['allow_tagging'] is bool) {
        _allowTagging = draft['allow_tagging'] as bool;
      }
      final dmPrivacy = draft['dm_privacy']?.toString();
      if (const {'everyone', 'following', 'none'}.contains(dmPrivacy)) {
        _dmPrivacy = dmPrivacy!;
      }
      _restoringDraft = false;
      if (mounted) _previewRevision.value++;
      if (!mounted || _editedBeforeDraftRestore) return;
      final hasDraftChanges = _nameCtrl.text != widget.user.fullName ||
          _userCtrl.text != widget.user.username ||
          _bioCtrl.text != (widget.user.bio ?? '') ||
          _websiteCtrl.text != (widget.user.website ?? '') ||
          _accountPrivate != widget.user.accountPrivate ||
          _showOnline != widget.user.showOnline ||
          _showBirthDate != widget.user.showBirthDate ||
          _allowTagging != widget.user.allowTagging ||
          _dmPrivacy != widget.user.dmPrivacy;
      if (hasDraftChanges) {
        setState(() {
          _draftRestored = true;
          _hasChanges = true;
        });
      }
    } catch (_) {
      _restoringDraft = false;
    }
  }

  Future<void> _clearDraft() async {
    _draftTimer?.cancel();
    try {
      await (await SharedPreferences.getInstance()).remove(_draftKey);
    } catch (_) {}
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _bioCtrl.dispose();
    _websiteCtrl.dispose();
    _previewRevision.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final p = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 90, maxWidth: 1000);
    if (p != null) {
      final bytes = await p.readAsBytes();
      if (!mounted) return;
      final cropped = await ProfileMediaCropperDialog.show(
        context,
        imageBytes: bytes,
        isAvatar: true,
      );
      if (cropped != null) {
        setState(() {
          _avatarBytes = cropped;
          _hasChanges = true;
        });
        _previewRevision.value++;
      }
    }
  }

  Future<void> _pickBanner() async {
    final p = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 90, maxWidth: 1400);
    if (p != null) {
      final bytes = await p.readAsBytes();
      if (!mounted) return;
      final cropped = await ProfileMediaCropperDialog.show(
        context,
        imageBytes: bytes,
        isAvatar: false,
      );
      if (cropped != null) {
        setState(() {
          _bannerBytes = cropped;
          _removeBannerRequested = false;
          _hasChanges = true;
        });
        _previewRevision.value++;
      }
    }
  }

  void _removeBanner() {
    setState(() {
      _bannerBytes = null;
      _removeBannerRequested = true;
      _hasChanges = true;
    });
    _previewRevision.value++;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _uploadLabel = 'Preparando cambios';
      _uploadProgress = null;
    });
    try {
      String? avatarUrl = widget.user.avatarUrl;
      if (_avatarBytes != null) {
        final cancelToken = dio.CancelToken();
        setState(() {
          _uploadLabel = 'Subiendo foto de perfil';
          _uploadProgress = 0;
          _uploadCancelToken = cancelToken;
        });
        avatarUrl = await ApiService.uploadAvatar(
          _avatarBytes!,
          throwOnError: true,
          cancelToken: cancelToken,
          onSendProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() =>
                  _uploadProgress = (sent / total).clamp(0, 1).toDouble());
            }
          },
        );
        _uploadCancelToken = null;
      }
      String? bannerUrl = _removeBannerRequested ? '' : widget.user.bannerUrl;
      if (_bannerBytes != null) {
        final cancelToken = dio.CancelToken();
        setState(() {
          _uploadLabel = 'Subiendo banner';
          _uploadProgress = 0;
          _uploadCancelToken = cancelToken;
        });
        bannerUrl = await ApiService.uploadBanner(
          _bannerBytes!,
          throwOnError: true,
          cancelToken: cancelToken,
          onSendProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() =>
                  _uploadProgress = (sent / total).clamp(0, 1).toDouble());
            }
          },
        );
        _uploadCancelToken = null;
      }
      if (mounted) {
        setState(() {
          _uploadLabel = 'Guardando perfil';
          _uploadProgress = null;
        });
      }
      await ApiService.updateProfile(
        fullName: _nameCtrl.text.trim(),
        username: _userCtrl.text.trim().toLowerCase(),
        phone: _phoneCtrl.text.trim(),
        bio: _bioCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
        avatarUrl: avatarUrl,
        bannerUrl: bannerUrl,
        accountPrivate: _accountPrivate,
        showOnline: _showOnline,
        showBirthDate: _showBirthDate,
        allowTagging: _allowTagging,
        dmPrivacy: _dmPrivacy,
      );

      if (!mounted) return;
      final auth = Provider.of<AuthService>(context, listen: false);
      var profileRefreshFailed = false;
      try {
        await auth.refreshProfile();
      } catch (_) {
        profileRefreshFailed = true;
      }

      if (!mounted) return;
      await _clearDraft();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const AdaptiveIcon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(profileRefreshFailed
              ? 'Perfil guardado; vuelve a cargar para actualizar la vista.'
              : 'Perfil guardado'),
        ]),
        backgroundColor: AppTheme.primaryColor,
        behavior: SnackBarBehavior.floating,
      ));
      setState(() {
        _hasChanges = false;
        _draftRestored = false;
      });
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        final cancelled = e is dio.DioException && dio.CancelToken.isCancel(e);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(cancelled
              ? 'Carga cancelada. Tus cambios siguen aquí.'
              : 'No se pudo guardar el perfil: $e'),
          backgroundColor:
              cancelled ? AppColors.of(context).cardElevated : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      _uploadCancelToken = null;
      if (mounted) {
        setState(() {
          _isSaving = false;
          _uploadProgress = null;
          _uploadLabel = null;
        });
      }
    }
  }

  Future<void> _showEmailChangeModal() async {
    final colors = AppColors.of(context);
    final emailInputCtrl = TextEditingController();
    final codeInputCtrl = TextEditingController();
    int step = 1;
    bool isProcessing = false;
    String? modalError;
    int resendCountdown = 60;
    Timer? countdownTimer;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.cardElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void startCountdown() {
              countdownTimer?.cancel();
              setModalState(() => resendCountdown = 60);
              countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
                if (resendCountdown > 0) {
                  setModalState(() => resendCountdown--);
                } else {
                  t.cancel();
                }
              });
            }

            Future<void> onRequestCode() async {
              final newEmail = emailInputCtrl.text.trim().toLowerCase();
              if (newEmail.isEmpty ||
                  !newEmail.contains('@') ||
                  !newEmail.contains('.')) {
                setModalState(() =>
                    modalError = 'Introduce un correo electrónico válido');
                return;
              }
              if (newEmail == _emailCtrl.text.trim().toLowerCase()) {
                setModalState(() =>
                    modalError = 'Introduce un correo distinto al actual');
                return;
              }

              setModalState(() {
                isProcessing = true;
                modalError = null;
              });

              final res = await ApiService.requestEmailChange(newEmail);
              setModalState(() => isProcessing = false);

              if (res['success'] == true) {
                setModalState(() {
                  step = 2;
                  modalError = null;
                });
                startCountdown();
              } else {
                setModalState(() =>
                    modalError = res['error'] ?? 'No se pudo enviar el código');
              }
            }

            Future<void> onConfirmCode() async {
              final newEmail = emailInputCtrl.text.trim().toLowerCase();
              final code = codeInputCtrl.text.trim();
              if (code.length < 6) {
                setModalState(
                    () => modalError = 'Introduce el código de 6 dígitos');
                return;
              }

              setModalState(() {
                isProcessing = true;
                modalError = null;
              });

              final res = await ApiService.confirmEmailChange(newEmail, code);
              setModalState(() => isProcessing = false);

              if (res['success'] == true) {
                countdownTimer?.cancel();
                setState(() {
                  _emailCtrl.text = newEmail;
                });
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                if (!mounted) return;
                final auth = Provider.of<AuthService>(context, listen: false);
                await auth.refreshProfile();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Row(
                    children: [
                      AdaptiveIcon(Icons.check_circle_rounded,
                          color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text('Correo verificado y actualizado con éxito'),
                    ],
                  ),
                  backgroundColor: Color(0xFF00C853),
                  behavior: SnackBarBehavior.floating,
                ));
              } else {
                setModalState(() => modalError =
                    res['error'] ?? 'Código incorrecto o expirado');
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          color: colors.primary.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: AdaptiveIcon(Icons.mark_email_read_rounded,
                            color: colors.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        step == 1 ? 'Cambiar correo' : 'Verificar nuevo correo',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    step == 1
                        ? 'Por motivos de seguridad, para modificar tu correo recibirás un código de verificación que debes confirmar.'
                        : 'Hemos enviado un código de 6 dígitos a ${emailInputCtrl.text.trim()}. Introdúcelo a continuación:',
                    style: TextStyle(
                        color: colors.subtext, fontSize: 13, height: 1.4),
                  ),
                  if (modalError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        modalError!,
                        style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (step == 1) ...[
                    TextField(
                      controller: emailInputCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: TextStyle(color: colors.text, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Nuevo correo electrónico',
                        hintText: 'nuevo_correo@ejemplo.com',
                        prefixIcon: AdaptiveIcon(Icons.email_outlined,
                            color: colors.subtext, size: 20),
                        filled: true,
                        fillColor: colors.inputBg,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.border)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.border)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: isProcessing ? null : onRequestCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text('Enviar código de verificación',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                  ] else ...[
                    TextField(
                      controller: codeInputCtrl,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: TextStyle(
                          color: colors.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 8),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '000000',
                        filled: true,
                        fillColor: colors.inputBg,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.border)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: colors.border)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: isProcessing ? null : onConfirmCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text('Confirmar y cambiar correo',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: resendCountdown > 0 || isProcessing
                          ? null
                          : onRequestCode,
                      child: Text(
                        resendCountdown > 0
                            ? 'Reenviar código en (${resendCountdown}s)'
                            : 'Reenviar código',
                        style: TextStyle(color: colors.subtext, fontSize: 12),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5865F2).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color:
                              const Color(0xFF5865F2).withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        const AdaptiveIcon(Icons.discord,
                            color: Color(0xFF5865F2), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '¿No recibes el código?',
                                style: TextStyle(
                                    color: Color(0xFF5865F2),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12),
                              ),
                              Text(
                                'Pide ayuda a soporte en nuestro Discord',
                                style: TextStyle(
                                    color: colors.subtext, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => UrlHelper.launchDiscord(),
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFF5865F2),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Discord',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    countdownTimer?.cancel();
    emailInputCtrl.dispose();
    codeInputCtrl.dispose();
  }

  Future<bool> _confirmDiscard() async {
    if (_isSaving) return false;
    if (!_hasChanges) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(context);
        return AlertDialog(
          backgroundColor: colors.cardElevated,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('¿Descartar cambios?',
              style:
                  TextStyle(color: colors.text, fontWeight: FontWeight.w800)),
          content: Text('Los cambios no guardados se perderán.',
              style: TextStyle(color: colors.subtext)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Seguir editando',
                    style: TextStyle(color: colors.primary))),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Descartar',
                    style: TextStyle(color: Colors.white))),
          ],
        );
      },
    );
    if (ok == true) await _clearDraft();
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return PopScope(
      canPop: !_hasChanges && !_isSaving,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        if (_isDiscarding) return;
        _isDiscarding = true;
        final nav = Navigator.of(context);
        final shouldPop = await _confirmDiscard();
        _isDiscarding = false;
        if (!mounted) return;
        if (shouldPop) {
          await _clearDraft();
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: AdaptiveIcon(Icons.close, color: colors.text),
            onPressed: () async {
              if (!_hasChanges) {
                Navigator.of(context).pop();
                return;
              }
              if (_isDiscarding) return;
              _isDiscarding = true;
              final nav = Navigator.of(context);
              final shouldPop = await _confirmDiscard();
              _isDiscarding = false;
              if (!mounted) return;
              if (shouldPop) {
                await _clearDraft();
                nav.pop();
              }
            },
          ),
          title: Text(
            'Editar perfil',
            style: TextStyle(
              color: colors.text,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          actions: [
            if (_isSaving && _uploadCancelToken == null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                ),
              )
            else if (!_isSaving)
              TextButton(
                onPressed: _hasChanges ? _save : null,
                child: Text(
                  'Guardar',
                  style: TextStyle(
                    color: _hasChanges
                        ? colors.primary
                        : colors.subtext.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            if (_isSaving && _uploadCancelToken != null)
              IconButton(
                tooltip: 'Cancelar carga',
                onPressed: () => _uploadCancelToken?.cancel('Carga cancelada'),
                icon: AdaptiveIcon(Icons.close_rounded, color: colors.text),
              ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: _buildProfileTab(colors),
        ),
      ),
    );
  }

  Widget _buildProfileTab(AppColors colors) {
    final hasExistingBanner = !_removeBannerRequested &&
        widget.user.bannerUrl != null &&
        widget.user.bannerUrl!.isNotEmpty;
    final hasBanner = _bannerBytes != null || hasExistingBanner;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_draftRestored)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              AdaptiveIcon(Icons.restore_rounded, color: colors.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Recuperamos tu borrador de edición del perfil.',
                    style: TextStyle(color: colors.text, fontSize: 12)),
              ),
            ]),
          ),
        if (_isSaving && _uploadLabel != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(_uploadLabel!,
                        style: TextStyle(
                            color: colors.text, fontWeight: FontWeight.w700)),
                  ),
                  if (_uploadProgress != null)
                    Text('${(_uploadProgress! * 100).round()}%',
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _uploadProgress,
                  color: colors.primary,
                  backgroundColor: colors.border,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [colors.primary, colors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                image: _bannerBytes != null
                    ? DecorationImage(
                        image: MemoryImage(_bannerBytes!),
                        fit: BoxFit.cover,
                      )
                    : (hasExistingBanner
                        ? DecorationImage(
                            image: NetworkImage(widget.user.bannerUrl!),
                            fit: BoxFit.cover,
                            onError: (_, __) {},
                          )
                        : null),
                boxShadow: colors.cardShadow,
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withValues(alpha: 0.05),
                            Colors.black.withValues(alpha: 0.45),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: hasBanner
                        ? const SizedBox()
                        : GestureDetector(
                            onTap: _pickBanner,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const AdaptiveIcon(
                                      Icons.add_photo_alternate_rounded,
                                      size: 28,
                                      color: Colors.white),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Añadir Banner',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  if (hasBanner)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _pickBanner,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.18)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AdaptiveIcon(Icons.camera_alt_rounded,
                                        size: 14, color: Colors.white),
                                    SizedBox(width: 5),
                                    Text(
                                      'Cambiar banner',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _removeBanner,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5484D),
                                  shape: BoxShape.circle,
                                ),
                                child: const AdaptiveIcon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                    color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              bottom: -34,
              child: GestureDetector(
                onTap: _pickAvatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.card,
                        border: Border.all(color: colors.bg, width: 3),
                      ),
                      child: ClipOval(
                        child: _avatarBytes != null
                            ? Image.memory(_avatarBytes!, fit: BoxFit.cover)
                            : (widget.user.avatarUrl.isNotEmpty
                                ? Image.network(
                                    UrlHelper.fixMediaUrl(widget.user.avatarUrl),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const AdaptiveIcon(Icons.person,
                                            size: 44, color: Colors.white))
                                : const AdaptiveIcon(Icons.person,
                                    size: 44, color: Colors.white)),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.bg, width: 2),
                        ),
                        child: AdaptiveIcon(Icons.camera_alt,
                            size: 14, color: colors.onPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 46),
        _buildLiveProfilePreview(colors),
        const SizedBox(height: 18),
        Card(
          color: colors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colors.border.withValues(alpha: 0.7)),
          ),
          child: ListTile(
            leading:
                AdaptiveIcon(Icons.workspace_premium_rounded, color: colors.primary),
            title: Text('Insignias del perfil',
                style:
                    TextStyle(color: colors.text, fontWeight: FontWeight.w800)),
            subtitle: Text('Elige cuáles mostrar en tu perfil.',
                style: TextStyle(color: colors.subtext, fontSize: 12)),
            trailing: AdaptiveIcon(Icons.chevron_right_rounded, color: colors.subtext),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BadgesScreen(
                    userId: widget.user.id,
                    isOwn: true,
                  ),
                ),
              );
              if (mounted) Navigator.of(context).pop(true);
            },
          ),
        ),
        const SizedBox(height: 16),
        _KField(
          controller: _nameCtrl,
          label: 'Nombre',
          hint: 'Tu nombre completo',
          maxLength: 60,
          validator: (v) {
            final name = v?.trim() ?? '';
            if (name.isEmpty) return 'El nombre no puede estar vacío';
            if (name.length < 2) return 'Usa al menos 2 caracteres';
            return null;
          },
        ),
        const SizedBox(height: 14),
        _KField(
          controller: _userCtrl,
          label: 'Username',
          hint: 'tu_usuario',
          prefixText: '@',
          maxLength: 24,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._]')),
          ],
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'El username no puede estar vacío';
            }
            if (v.trim().length < 3 || v.trim().length > 24) {
              return 'Usa entre 3 y 24 caracteres';
            }
            if (v.contains(' ')) return 'El username no puede tener espacios';
            if (!RegExp(r'^[a-zA-Z0-9._]+$').hasMatch(v)) {
              return 'Solo letras, números, puntos y guiones bajos';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        _KField(
          controller: _phoneCtrl,
          label: 'Número de teléfono',
          hint: '+34 600 000 000',
          validator: (v) {
            final phone = v?.trim() ?? '';
            if (phone.isEmpty) return null;
            if (!RegExp(r'^\+?[0-9 ().-]{7,20}$').hasMatch(phone) ||
                phone.replaceAll(RegExp(r'\D'), '').length < 7) {
              return 'Revisa el formato del número';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: colors.inputBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Cuenta vinculada',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.subtext,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AdaptiveIcon(Icons.verified_rounded,
                            size: 12, color: Color(0xFF00C853)),
                        SizedBox(width: 4),
                        Text(
                          'Verificado',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF00C853),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  AdaptiveIcon(Icons.mail_outline_rounded,
                      size: 18, color: colors.subtext),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _emailCtrl.text.isNotEmpty
                          ? _emailCtrl.text
                          : 'Sin correo registrado',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _showEmailChangeModal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Cambiar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Por seguridad, cambiar tu correo requiere verificar un código enviado por email.',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.subtext.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _KField(
          controller: _bioCtrl,
          label: 'Bio',
          hint: 'Cuéntanos algo sobre ti...',
          maxLines: 4,
          maxLength: 160,
        ),
        const SizedBox(height: 14),
        _KField(
          controller: _websiteCtrl,
          label: 'Sitio web',
          hint: 'https://tusitio.com',
          maxLength: 500,
          keyboardType: TextInputType.url,
          validator: (value) {
            final website = value?.trim() ?? '';
            if (website.isEmpty) return null;
            final uri = Uri.tryParse(website);
            if (uri == null ||
                !const {'http', 'https'}.contains(uri.scheme.toLowerCase()) ||
                uri.host.isEmpty ||
                uri.userInfo.isNotEmpty) {
              return 'Introduce una URL completa que empiece por http:// o https://';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
            boxShadow: colors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                AdaptiveIcon(Icons.lock_outlined, size: 16, color: colors.primary),
                const SizedBox(width: 6),
                Text('Privacidad',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: colors.text)),
              ]),
              const SizedBox(height: 8),
              _switchRow(
                icon: Icons.lock_rounded,
                title: 'Cuenta privada',
                subtitle: 'Solo tus seguidores ven tus publicaciones',
                value: _accountPrivate,
                colors: colors,
                onChanged: (v) => setState(() {
                  _accountPrivate = v;
                  _hasChanges = true;
                  _previewRevision.value++;
                  _scheduleDraftSave();
                }),
              ),
              _switchRow(
                icon: Icons.wifi_tethering_rounded,
                title: 'Mostrar estado en línea',
                subtitle: 'Otros ven cuando estás activo',
                value: _showOnline,
                colors: colors,
                onChanged: (v) => setState(() {
                  _showOnline = v;
                  _hasChanges = true;
                  _previewRevision.value++;
                  _scheduleDraftSave();
                }),
              ),
              _switchRow(
                icon: Icons.cake_rounded,
                title: 'Mostrar fecha de nacimiento',
                subtitle: 'Visible en tu perfil público',
                value: _showBirthDate,
                colors: colors,
                onChanged: (v) => setState(() {
                  _showBirthDate = v;
                  _hasChanges = true;
                  _previewRevision.value++;
                  _scheduleDraftSave();
                }),
              ),
              _switchRow(
                icon: Icons.local_offer_rounded,
                title: 'Permitir etiquetado',
                subtitle: 'Otros pueden etiquetarte',
                value: _allowTagging,
                colors: colors,
                onChanged: (v) => setState(() {
                  _allowTagging = v;
                  _hasChanges = true;
                  _previewRevision.value++;
                  _scheduleDraftSave();
                }),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: AdaptiveIcon(Icons.message_rounded,
                        color: colors.primary, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mensajes directos',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: colors.text)),
                        const SizedBox(height: 2),
                        Text('¿Quién puede enviarte mensajes?',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12)),
                      ],
                    ),
                  ),
                  DropdownButton<String>(
                    value: _dmPrivacy,
                    dropdownColor: colors.cardElevated,
                    style: TextStyle(color: colors.text),
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'everyone', child: Text('Todos')),
                      DropdownMenuItem(
                          value: 'following', child: Text('Solo quienes sigo')),
                      DropdownMenuItem(value: 'none', child: Text('Nadie')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _dmPrivacy = v;
                          _hasChanges = true;
                          _previewRevision.value++;
                          _scheduleDraftSave();
                        });
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  void _openFullProfilePreview() {
    final colors = AppColors.of(context);
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => _FullProfilePreviewPage(
        revision: _previewRevision,
        startInLightMode: !colors.isDark,
        contentBuilder: (previewContext,
                previewColors,
                isFollower,
                onAudienceChanged,
                bioExpanded,
                toggleBio,
                selectedTab,
                onTabChanged) =>
            _buildFullProfilePreview(
          previewContext,
          previewColors,
          isFollower: isFollower,
          onAudienceChanged: onAudienceChanged,
          bioExpanded: bioExpanded,
          onToggleBio: toggleBio,
          selectedTab: selectedTab,
          onTabChanged: onTabChanged,
        ),
      ),
    ));
  }

  Widget _buildLiveProfilePreview(AppColors colors) {
    final displayName =
        _nameCtrl.text.trim().isEmpty ? 'Tu nombre' : _nameCtrl.text.trim();
    final username =
        _userCtrl.text.trim().isEmpty ? 'tu_usuario' : _userCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AdaptiveIcon(Icons.visibility_rounded,
                    color: colors.primary, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('¿Deseas ver una vista previa?',
                        style: TextStyle(
                            color: colors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 14)),
                    const SizedBox(height: 3),
                    Text('Mira cómo verán tu perfil los demás.',
                        style: TextStyle(
                            color: colors.subtext, fontSize: 12, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _buildPreviewBanner(colors, height: 82),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              _buildPreviewAvatar(colors, size: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: colors.text,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                      ),
                      if (widget.user.isVerified) ...[
                        const SizedBox(width: 4),
                        AdaptiveIcon(Icons.verified_rounded,
                            color: colors.primary, size: 15),
                      ],
                    ]),
                    Text('@$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12)),
                  ],
                ),
              ),
              if (_accountPrivate)
                Tooltip(
                  message: 'Cuenta privada',
                  child:
                      AdaptiveIcon(Icons.lock_rounded, color: colors.subtext, size: 17),
                ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(bio,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.subtext, fontSize: 12)),
          ],
          const SizedBox(height: 13),
          Container(
            width: double.infinity,
            height: 46,
            decoration: BoxDecoration(
              gradient: colors.primaryGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: colors.glowShadow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _openFullProfilePreview,
                borderRadius: BorderRadius.circular(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AdaptiveIcon(Icons.open_in_full_rounded,
                        size: 16, color: colors.onPrimary),
                    const SizedBox(width: 8),
                    Text(
                      'Ver vista previa',
                      style: TextStyle(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBanner(AppColors colors, {required double height}) {
    final bannerUrl = widget.user.bannerUrl;
    Widget fallback({bool failed = false}) => Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(gradient: colors.primaryGradient),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdaptiveIcon(failed ? Icons.broken_image_outlined : Icons.image_rounded,
                  color: colors.onPrimary.withValues(alpha: 0.8), size: 18),
              const SizedBox(width: 7),
              Text(
                failed ? 'No se pudo cargar el banner' : 'Banner de perfil',
                style: TextStyle(
                    color: colors.onPrimary.withValues(alpha: 0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
        );

    Widget image;
    if (_bannerBytes != null) {
      image = Image.memory(
        _bannerBytes!,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(failed: true),
      );
    } else if (!_removeBannerRequested &&
        bannerUrl != null &&
        bannerUrl.isNotEmpty) {
      image = Image.network(
        bannerUrl,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              fallback(),
              Align(
                alignment: Alignment.bottomCenter,
                child: LinearProgressIndicator(
                  value: progress.expectedTotalBytes == null
                      ? null
                      : progress.cumulativeBytesLoaded /
                          progress.expectedTotalBytes!,
                  minHeight: 3,
                  color: colors.onPrimary,
                  backgroundColor: colors.onPrimary.withValues(alpha: 0.2),
                ),
              ),
            ],
          );
        },
        errorBuilder: (_, __, ___) => fallback(failed: true),
      );
    } else {
      image = fallback();
    }
    return SizedBox(height: height, width: double.infinity, child: image);
  }

  Widget _buildPreviewAvatar(AppColors colors, {required double size}) {
    Widget fallback() => Container(
          width: size,
          height: size,
          color: colors.primary.withValues(alpha: 0.16),
          alignment: Alignment.center,
          child: AdaptiveIcon(Icons.person_rounded,
              color: colors.primary, size: size * 0.56),
        );

    Widget image;
    if (_avatarBytes != null) {
      image = Image.memory(
        _avatarBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    } else if (widget.user.avatarUrl.isNotEmpty) {
      image = Image.network(
        widget.user.avatarUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : SizedBox(
                width: size,
                height: size,
                child: Center(
                  child: SizedBox(
                    width: size * 0.28,
                    height: size * 0.28,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: colors.primary),
                  ),
                ),
              ),
        errorBuilder: (_, __, ___) => fallback(),
      );
    } else {
      image = fallback();
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.card,
        shape: BoxShape.circle,
        border: Border.all(color: colors.primary, width: 3),
        boxShadow: colors.cardShadow,
      ),
      child: ClipOval(child: image),
    );
  }

  Widget _previewBadge(AppColors colors,
      {required String label, required Color color, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          AdaptiveIcon(icon, color: color, size: 13),
          const SizedBox(width: 4),
        ],
        Text(label,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 10)),
      ]),
    );
  }

  Widget _buildFullProfilePreview(
    BuildContext context,
    AppColors colors, {
    required bool isFollower,
    required ValueChanged<bool> onAudienceChanged,
    required bool bioExpanded,
    required VoidCallback onToggleBio,
    required int selectedTab,
    required ValueChanged<int> onTabChanged,
  }) {
    final displayName =
        _nameCtrl.text.trim().isEmpty ? 'Tu nombre' : _nameCtrl.text.trim();
    final username =
        _userCtrl.text.trim().isEmpty ? 'tu_usuario' : _userCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    final website = _websiteCtrl.text.trim();
    final isLocked = _accountPrivate && !isFollower;
    final staffRole = widget.user.staffRole;
    final joined = widget.user.createdAt;
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre'
    ];

    final badges = <Widget>[
      if (staffRole != StaffRole.none)
        _previewBadge(colors,
            label: staffRole.label,
            color: staffRole.color,
            icon: staffRole.icon),
      if (widget.user.isBetaTester && staffRole != StaffRole.betatester)
        _previewBadge(colors,
            label: 'BETA TESTER',
            color: const Color(0xFF06B6D4),
            icon: Icons.science_rounded),
      if ((widget.user.equippedBadgeId ?? '').isNotEmpty)
        _previewBadge(colors,
            label: 'INSIGNIA',
            color: const Color(0xFFF59E0B),
            icon: Icons.workspace_premium_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isFollower ? 'Vista de seguidor' : 'Vista de visitante',
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 14)),
              const SizedBox(height: 3),
              Text('Comprueba también cómo se ve si te siguen.',
                  style: TextStyle(color: colors.subtext, fontSize: 12)),
              const SizedBox(height: 9),
              Wrap(spacing: 8, children: [
                ChoiceChip(
                  selected: !isFollower,
                  label: const Text('Visitante'),
                  avatar: const AdaptiveIcon(Icons.visibility_outlined, size: 16),
                  onSelected: (_) => onAudienceChanged(false),
                ),
                ChoiceChip(
                  selected: isFollower,
                  label: const Text('Seguidor'),
                  avatar: const AdaptiveIcon(Icons.people_alt_outlined, size: 16),
                  onSelected: (_) => onAudienceChanged(true),
                ),
              ]),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.border),
            boxShadow: colors.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPreviewBanner(colors, height: 164),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 58, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(displayName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: colors.text,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 23,
                                      letterSpacing: -0.4)),
                            ),
                            if (widget.user.isCeo)
                              const Padding(
                                padding: EdgeInsets.only(left: 6),
                                child:
                                    Text('👑', style: TextStyle(fontSize: 20)),
                              )
                            else if (widget.user.isVerified)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: AdaptiveIcon(Icons.verified_rounded,
                                    color: colors.primary, size: 20),
                              ),
                          ]),
                          const SizedBox(height: 2),
                          Text('@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: colors.subtext,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14)),
                          if (badges.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(spacing: 6, runSpacing: 6, children: badges),
                          ],
                          const SizedBox(height: 14),
                          if (bio.isNotEmpty)
                            Text(bio,
                                maxLines: bioExpanded ? null : 3,
                                overflow: bioExpanded
                                    ? TextOverflow.visible
                                    : TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: colors.text,
                                    fontSize: 14,
                                    height: 1.45))
                          else
                            Text('Cuéntale a la comunidad algo sobre ti.',
                                style: TextStyle(
                                    color: colors.subtext,
                                    fontSize: 14,
                                    fontStyle: FontStyle.italic)),
                          if (bio.length > 120) ...[
                            const SizedBox(height: 2),
                            TextButton(
                              onPressed: onToggleBio,
                              style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap),
                              child:
                                  Text(bioExpanded ? 'Ver menos' : 'Leer más'),
                            ),
                          ],
                          if (website.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () {
                                final uri = Uri.tryParse(website);
                                if (uri != null &&
                                    const {'http', 'https'}
                                        .contains(uri.scheme.toLowerCase()) &&
                                    uri.host.isNotEmpty &&
                                    uri.userInfo.isEmpty) {
                                  unawaited(launchUrl(uri,
                                      mode: LaunchMode.externalApplication));
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AdaptiveIcon(Icons.link_rounded,
                                        size: 16, color: colors.primary),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(website,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: colors.primary,
                                              fontWeight: FontWeight.w700,
                                              decoration:
                                                  TextDecoration.underline,
                                              decorationColor: colors.primary)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (joined != null) ...[
                            const SizedBox(height: 10),
                            Row(children: [
                              AdaptiveIcon(Icons.calendar_month_rounded,
                                  size: 16, color: colors.subtext),
                              const SizedBox(width: 6),
                              Text(
                                  'Se unió en ${months[joined.month - 1]} de ${joined.year}',
                                  style: TextStyle(
                                      color: colors.subtext, fontSize: 12)),
                            ]),
                          ],
                          const SizedBox(height: 17),
                          Row(
                            children: [
                              _previewStat(colors, widget.user.postsCount,
                                  'Publicaciones'),
                              _previewStat(colors, widget.user.followersCount,
                                  'Seguidores'),
                              _previewStat(colors, widget.user.followingCount,
                                  'Siguiendo'),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: null,
                                icon: const AdaptiveIcon(Icons.person_add_alt_1_rounded,
                                    size: 17),
                                label: const Text('Seguir'),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: null,
                                icon: const AdaptiveIcon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 17),
                                label: const Text('Mensaje'),
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 20,
                  top: 112,
                  child: _buildPreviewAvatar(colors, size: 94),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _pickBanner,
                icon: const AdaptiveIcon(Icons.wallpaper_rounded, size: 16),
                label: const Text('Ajustar portada'),
              ),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _pickAvatar,
                icon: const AdaptiveIcon(Icons.account_circle_outlined, size: 16),
                label: const Text('Cambiar foto'),
              ),
            ],
          ),
        ),
        if (isLocked)
          _buildPrivatePreviewNotice(colors)
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  _previewTab(colors, 0, selectedTab, 'Publicaciones',
                      Icons.grid_view_rounded, onTabChanged),
                  _previewTab(colors, 1, selectedTab, 'Multimedia',
                      Icons.image_outlined, onTabChanged),
                  _previewTab(colors, 2, selectedTab, 'Me gusta',
                      Icons.favorite_border_rounded, onTabChanged),
                ],
              ),
            ),
          ),
          _buildPreviewPost(colors, displayName, username, selectedTab),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _previewStat(AppColors colors, int count, String label) {
    return Expanded(
      child: Column(children: [
        Text('$count',
            style: TextStyle(
                color: colors.text, fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.subtext, fontSize: 11)),
      ]),
    );
  }

  Widget _buildPrivatePreviewNotice(AppColors colors) => Container(
        margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border),
        ),
        child: Column(children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle),
            child: AdaptiveIcon(Icons.lock_rounded, color: colors.primary, size: 26),
          ),
          const SizedBox(height: 12),
          Text('Esta cuenta es privada',
              style: TextStyle(
                  color: colors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text('Un visitante verá el perfil, pero no tus publicaciones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.subtext, fontSize: 13)),
        ]),
      );

  Widget _previewTab(AppColors colors, int index, int selectedTab, String label,
      IconData icon, ValueChanged<int> onTabChanged) {
    final selected = index == selectedTab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onTabChanged(index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? colors.primary.withValues(alpha: 0.13) : null,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: colors.primary.withValues(alpha: 0.55))
                : null,
          ),
          child: Column(children: [
            AdaptiveIcon(icon,
                size: 17, color: selected ? colors.primary : colors.subtext),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: selected ? colors.primary : colors.subtext,
                    fontSize: 10,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  Widget _buildPreviewPost(
      AppColors colors, String displayName, String username, int selectedTab) {
    final String content;
    if (selectedTab == 1) {
      content = 'Tus fotos y vídeos aparecerán en esta pestaña.';
    } else if (selectedTab == 2) {
      content = 'Aquí se mostrarán las publicaciones que te gustan.';
    } else {
      content = 'Así se verá una publicación en tu perfil.';
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _buildPreviewAvatar(colors, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: colors.text, fontWeight: FontWeight.w800)),
              Text('@$username · Vista previa',
                  style: TextStyle(color: colors.subtext, fontSize: 11)),
            ]),
          ),
          AdaptiveIcon(Icons.more_horiz_rounded, color: colors.subtext),
        ]),
        const SizedBox(height: 15),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(children: [
            AdaptiveIcon(Icons.article_outlined, color: colors.primary, size: 28),
            const SizedBox(height: 7),
            Text(content,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.subtext, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 13),
        Row(children: [
          AdaptiveIcon(Icons.favorite_border_rounded, color: colors.subtext, size: 19),
          const SizedBox(width: 19),
          AdaptiveIcon(Icons.mode_comment_outlined, color: colors.subtext, size: 19),
          const SizedBox(width: 19),
          AdaptiveIcon(Icons.repeat_rounded, color: colors.subtext, size: 19),
          const Spacer(),
          AdaptiveIcon(Icons.bookmark_border_rounded, color: colors.subtext, size: 19),
        ]),
      ]),
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required AppColors colors,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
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
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: colors.text)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(color: colors.subtext, fontSize: 12)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: colors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

typedef _ProfilePreviewContentBuilder = Widget Function(
  BuildContext context,
  AppColors colors,
  bool isFollower,
  ValueChanged<bool> onAudienceChanged,
  bool bioExpanded,
  VoidCallback onToggleBio,
  int selectedTab,
  ValueChanged<int> onTabChanged,
);

class _FullProfilePreviewPage extends StatefulWidget {
  final ValueListenable<int> revision;
  final bool startInLightMode;
  final _ProfilePreviewContentBuilder contentBuilder;

  const _FullProfilePreviewPage({
    required this.revision,
    required this.startInLightMode,
    required this.contentBuilder,
  });

  @override
  State<_FullProfilePreviewPage> createState() =>
      _FullProfilePreviewPageState();
}

class _FullProfilePreviewPageState extends State<_FullProfilePreviewPage> {
  late bool _lightMode = widget.startInLightMode;
  bool _asFollower = false;
  bool _bioExpanded = false;
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.revision,
      builder: (context, _, __) {
        final colors = _lightMode ? AppColors.light : AppColors.dark;
        return Theme(
          data: _lightMode ? AppTheme.lightTheme : AppTheme.darkTheme,
          child: Scaffold(
            backgroundColor: colors.bg,
            appBar: AppBar(
              backgroundColor: colors.surface,
              foregroundColor: colors.text,
              title: Text('Vista previa del perfil',
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 17)),
              actions: [
                IconButton(
                  tooltip:
                      _lightMode ? 'Ver en modo oscuro' : 'Ver en modo claro',
                  onPressed: () => setState(() => _lightMode = !_lightMode),
                  icon: AdaptiveIcon(
                      _lightMode
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      color: colors.primary),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: widget.contentBuilder(
                context,
                colors,
                _asFollower,
                (value) => setState(() => _asFollower = value),
                _bioExpanded,
                () => setState(() => _bioExpanded = !_bioExpanded),
                _selectedTab,
                (value) => setState(() => _selectedTab = value),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLines;
  final int? maxLength;
  final String? prefixText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  const _KField({
    required this.controller,
    required this.label,
    required this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.prefixText,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(label,
                        style: TextStyle(
                            color: colors.subtext,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                  if (maxLength != null)
                    Text('${value.text.length}/$maxLength',
                        style: TextStyle(
                            color: colors.subtext.withValues(alpha: .8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                ],
              ),
              TextFormField(
                controller: controller,
                maxLines: maxLines,
                maxLength: maxLength,
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                validator: validator,
                style: TextStyle(
                    color: colors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(
                      color: colors.subtext.withValues(alpha: .6),
                      fontWeight: FontWeight.w400),
                  prefixText: prefixText,
                  prefixStyle:
                      TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
                  isDense: true,
                  filled: false,
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.only(top: 4, bottom: 6),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
