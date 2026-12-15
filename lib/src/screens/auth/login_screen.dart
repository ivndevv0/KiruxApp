import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';
import 'register_screen.dart';
import '../home/home_screen.dart';
import 'forgot_password_screen.dart';
import '../../widgets/dialogs/offline_minigame_dialog.dart';

class LoginScreen extends StatefulWidget {
  final String? initialEmail;
  final bool isAddingAccount;
  const LoginScreen(
      {super.key, this.initialEmail, this.isAddingAccount = false});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _error;
  int _loginAttempts = 0;
  DateTime? _nextAllowedAttempt;

  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;

  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailCtrl.text = widget.initialEmail!;
    }
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();

    _shakeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 450));
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.easeOut));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showOfflineGameOnStartup();
    });
  }

  Future<void> _showOfflineGameOnStartup() async {
    final reachable = await ApiService.hasNetworkConnection();
    if (!reachable && mounted) {
      await OfflineMinigameDialog.show(context);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _animCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _shakeError(String message) {
    HapticFeedback.mediumImpact();
    setState(() => _error = message);
    _shakeCtrl.forward(from: 0);
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      _shakeError('Revisa los campos marcados');
      return;
    }

    final rawIdentifier = _emailCtrl.text.trim();
    final identifier = rawIdentifier.startsWith('@')
        ? rawIdentifier.substring(1).toLowerCase()
        : rawIdentifier.toLowerCase();
    final password = _passwordCtrl.text;

    if (_nextAllowedAttempt != null &&
        DateTime.now().isBefore(_nextAllowedAttempt!)) {
      final secsLeft =
          _nextAllowedAttempt!.difference(DateTime.now()).inSeconds + 1;
      _shakeError(
          'Demasiados intentos. Espera $secsLeft segundo${secsLeft == 1 ? '' : 's'}.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final ok = await auth.login(identifier, password);
      if (!mounted) return;

      if (ok) {
        if (auth.requiresSecondFactor) {
          final verified = await _show2FAVerificationModal(auth.pendingUserId!);
          if (!verified) {
            auth.cancelPendingLogin();
            if (mounted) setState(() => _isLoading = false);
            return;
          }
        }
        final currentUid = auth.currentUserId;

        if (!mounted) return;

        try {
          final sec = await ApiService.checkGlobalPasswordResetRequirement();
          if (sec['force_all_password_reset'] == true &&
              currentUid != null &&
              currentUid.isNotEmpty) {
            final prefs = await SharedPreferences.getInstance();
            final userLastReset =
                prefs.getString('last_password_updated_at_$currentUid');
            final enforceAt = sec['force_password_reset_at']?.toString();
            bool needsChange = false;
            if (userLastReset == null) {
              needsChange = true;
            } else if (enforceAt != null) {
              final enforceDt = DateTime.tryParse(enforceAt);
              final userResetDt = DateTime.tryParse(userLastReset);
              if (enforceDt != null &&
                  (userResetDt == null || userResetDt.isBefore(enforceDt))) {
                needsChange = true;
              }
            }
            if (needsChange && mounted) {
              setState(() => _isLoading = false);
              await _showSetPasswordModal(
                userId: currentUid,
                email: auth.user?['email']?.toString() ?? identifier,
                username: '',
                isForcedReset: true,
              );
              return;
            }
          }
        } catch (_) {}

        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const HomeScreen(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 500),
          ),
          (route) => false,
        );
      } else {
        _loginAttempts++;
        final delaySecs = (_loginAttempts >= 3)
            ? (1 << (_loginAttempts - 2)).clamp(1, 60)
            : 0;
        if (delaySecs > 0 && mounted) {
          setState(() => _nextAllowedAttempt =
              DateTime.now().add(Duration(seconds: delaySecs)));
        }
        _shakeError('Email o contraseña incorrectos');
      }
    } on AuthException catch (e) {
      _loginAttempts++;
      if (mounted) _shakeError(e.message);
    } on NeedsPasswordSetupException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: e.email.isNotEmpty ? e.email : _emailCtrl.text.trim(),
        ),
      ));
      return;
    } on Exception catch (e) {
      if (mounted) _shakeError(e.toString().replaceFirst('Exception: ', ''));
    } catch (_) {
      if (mounted) _shakeError('Error de conexión. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showSetPasswordModal({
    required String userId,
    required String email,
    required String username,
    bool isForcedReset = false,
  }) async {
    final colors = AppColors.of(context);
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool isLoading = false;
    String? localError;
    bool obscure1 = true;
    bool obscure2 = true;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setModalState) {
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.subtext.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    AdaptiveIcon(
                        isForcedReset
                            ? Icons.security_rounded
                            : Icons.lock_reset_rounded,
                        color: isForcedReset
                            ? Colors.orangeAccent
                            : colors.primary,
                        size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isForcedReset
                                  ? 'Actualización obligatoria'
                                  : 'Establece tu contraseña',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: colors.text),
                            ),
                            if (username.isNotEmpty)
                              Text('@$username',
                                  style: TextStyle(
                                      fontSize: 13, color: colors.subtext))
                            else
                              Text(email,
                                  style: TextStyle(
                                      fontSize: 13, color: colors.subtext)),
                          ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (isForcedReset ? Colors.orange : colors.primary)
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (isForcedReset ? Colors.orange : colors.primary)
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(children: [
                      AdaptiveIcon(
                          isForcedReset
                              ? Icons.warning_amber_rounded
                              : Icons.info_outline_rounded,
                          color: isForcedReset
                              ? Colors.orangeAccent
                              : colors.primary,
                          size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isForcedReset
                              ? 'La administración ha solicitado una actualización obligatoria de contraseña para proteger tu cuenta. Establece una nueva contraseña para continuar.'
                              : 'Tu cuenta fue creada con el sistema antiguo. Elige una nueva contraseña para continuar.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isForcedReset
                                ? Colors.orangeAccent
                                : colors.primary,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (localError != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(children: [
                        const AdaptiveIcon(Icons.error_outline_rounded,
                            color: Colors.red, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(localError!,
                                style: const TextStyle(
                                    color: Colors.red, fontSize: 13))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: newPassCtrl,
                    obscureText: obscure1,
                    decoration: InputDecoration(
                      labelText: 'Nueva contraseña',
                      prefixIcon:
                          AdaptiveIcon(Icons.lock_outlined, color: colors.primary),
                      suffixIcon: IconButton(
                        icon: AdaptiveIcon(obscure1
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () =>
                            setModalState(() => obscure1 = !obscure1),
                      ),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.primary, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: confirmPassCtrl,
                    obscureText: obscure2,
                    decoration: InputDecoration(
                      labelText: 'Confirmar contraseña',
                      prefixIcon:
                          AdaptiveIcon(Icons.lock_outlined, color: colors.primary),
                      suffixIcon: IconButton(
                        icon: AdaptiveIcon(obscure2
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () =>
                            setModalState(() => obscure2 = !obscure2),
                      ),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.primary, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: isLoading
                          ? null
                          : () async {
                              final newPass = newPassCtrl.text;
                              final confirmPass = confirmPassCtrl.text;
                              if (newPass.length < 10) {
                                setModalState(
                                    () => localError = 'Mínimo 10 caracteres');
                                return;
                              }
                              if (newPass != confirmPass) {
                                setModalState(() => localError =
                                    'Las contraseñas no coinciden');
                                return;
                              }
                              setModalState(() {
                                isLoading = true;
                                localError = null;
                              });
                              final auth =
                                  Provider.of<AuthService>(ctx, listen: false);
                              final ok = await auth.setPassword(
                                newPassword: newPass,
                                userId: userId.isNotEmpty ? userId : null,
                                email: email.isNotEmpty ? email : null,
                              );
                              if (ok && ctx.mounted) {
                                if (userId.isNotEmpty) {
                                  try {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setString(
                                      'last_password_updated_at_$userId',
                                      DateTime.now().toUtc().toIso8601String(),
                                    );
                                  } catch (_) {}
                                }
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop();
                                }
                                if (mounted) {
                                  Navigator.of(context).pushAndRemoveUntil(
                                    PageRouteBuilder(
                                      pageBuilder: (_, __, ___) =>
                                          const HomeScreen(),
                                      transitionsBuilder:
                                          (_, anim, __, child) =>
                                              FadeTransition(
                                                  opacity: anim, child: child),
                                      transitionDuration:
                                          const Duration(milliseconds: 500),
                                    ),
                                    (route) => false,
                                  );
                                }
                              } else {
                                setModalState(() {
                                  isLoading = false;
                                  localError =
                                      'Error al establecer contraseña. Inténtalo de nuevo.';
                                });
                              }
                            },
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white))
                          : const Text('Establecer contraseña',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
    newPassCtrl.dispose();
    confirmPassCtrl.dispose();
  }

  Future<bool> _show2FAVerificationModal(String userId) async {
    final colors = AppColors.of(context);
    final codeCtrl = TextEditingController();
    bool isVerifying = false;
    String? localError;

    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: colors.cardElevated,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              24, 24, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00C853).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00C853).withValues(alpha: 0.2),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const AdaptiveIcon(Icons.shield_rounded,
                        color: Color(0xFF00C853), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Verificación en Dos Pasos (2FA)',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: colors.text)),
                        const SizedBox(height: 2),
                        const Text('Comprobando titularidad de la cuenta',
                            style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF00C853),
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Introduce tu PIN de seguridad o uno de tus códigos de recuperación de rescate (KX-XXXX-XXXX):',
                style:
                    TextStyle(fontSize: 13, color: colors.subtext, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: codeCtrl,
                autofocus: true,
                style: TextStyle(
                    color: colors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2),
                decoration: InputDecoration(
                  hintText: 'PIN o Código KX-...',
                  hintStyle: TextStyle(
                      color: colors.subtext, letterSpacing: 0, fontSize: 14),
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.2),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.border)),
                  errorText: localError,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isVerifying
                          ? null
                          : () => Navigator.pop(sheetContext, false),
                      style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: isVerifying
                          ? null
                          : () async {
                              final input = codeCtrl.text.trim();
                              if (input.isEmpty) {
                                setSheetState(() =>
                                    localError = 'Ingresa tu PIN o código');
                                return;
                              }
                              setSheetState(() {
                                isVerifying = true;
                                localError = null;
                              });

                              bool ok = false;
                              try {
                                ok = await context
                                    .read<AuthService>()
                                    .completeSecondFactor(input);
                              } catch (_) {
                                ok = false;
                              }

                              if (!sheetContext.mounted) return;
                              if (ok) {
                                Navigator.pop(sheetContext, true);
                              } else {
                                setSheetState(() {
                                  isVerifying = false;
                                  localError =
                                      'PIN o código de seguridad inválido';
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00C853),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: isVerifying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text('Verificar Acceso',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return result == true;
  }

  Future<void> _showForgotPassword() async {
    final enabled = await ApiService.isPasswordRecoveryEnabled();
    if (!mounted) return;
    if (!enabled) {
      final colors = AppColors.of(context);
      showModalBottomSheet(
        context: context,
        backgroundColor: colors.cardElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const AdaptiveIcon(Icons.lock_clock_rounded,
                    color: Colors.redAccent, size: 28),
              ),
              const SizedBox(height: 16),
              Text(
                'Recuperación Desactivada',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.text),
              ),
              const SizedBox(height: 10),
              Text(
                'La recuperación de contraseñas ha sido desactivada temporalmente por los administradores de Kirux por motivos de seguridad o mantenimiento.\n\nPor favor, contacta al soporte técnico si requieres asistencia con tu cuenta.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 13, color: colors.subtext, height: 1.4),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Entendido',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ForgotPasswordScreen(initialEmail: _emailCtrl.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: widget.isAddingAccount
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon:
                    AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: colors.text),
                onPressed: () => Navigator.pop(context),
              ),
              title: Text(
                'Añadir cuenta',
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            )
          : null,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: colors.bg,
            gradient: LinearGradient(
              colors: [colors.bg, colors.surface],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: AutofillGroup(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Semantics(
                            label: 'Kirux',
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: colors.glowShadow,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Image.asset(
                                  'assets/images/favicon.png',
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text('KIRUX',
                              style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                  color: colors.text,
                                  letterSpacing: 10)),
                          const SizedBox(height: 6),
                          Text('¡Bienvenido a kirux!',
                              style: TextStyle(
                                  color: colors.subtext,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 40),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            alignment: Alignment.topCenter,
                            child: _error == null
                                ? const SizedBox.shrink()
                                : AnimatedBuilder(
                                    animation: _shakeAnim,
                                    builder: (context, child) =>
                                        Transform.translate(
                                      offset: Offset(_shakeAnim.value, 0),
                                      child: child,
                                    ),
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 16),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: Colors.red
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              color: Colors.red
                                                  .withValues(alpha: 0.3)),
                                        ),
                                        child: Row(children: [
                                          const AdaptiveIcon(
                                              Icons.error_outline_rounded,
                                              color: Colors.red,
                                              size: 18),
                                          const SizedBox(width: 10),
                                          Expanded(
                                              child: Text(_error!,
                                                  style: const TextStyle(
                                                      color: Colors.red,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500))),
                                        ]),
                                      ),
                                    ),
                                  ),
                          ),
                          _InputField(
                            controller: _emailCtrl,
                            focusNode: _emailFocus,
                            hint: 'Correo, usuario o teléfono',
                            icon: Icons.person_outline_rounded,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email,
                              AutofillHints.telephoneNumber
                            ],
                            readOnly: _isLoading,
                            onFieldSubmitted: (_) => FocusScope.of(context)
                                .requestFocus(_passwordFocus),
                            validator: (v) {
                              final value = (v ?? '').trim();
                              if (value.isEmpty) {
                                return 'Introduce tu correo, usuario o teléfono';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _InputField(
                            controller: _passwordCtrl,
                            focusNode: _passwordFocus,
                            hint: 'Contraseña',
                            icon: Icons.lock_outlined,
                            obscure: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            readOnly: _isLoading,
                            onFieldSubmitted: (_) => _login(),
                            validator: (v) {
                              if ((v ?? '').isEmpty) {
                                return 'Introduce tu contraseña';
                              }
                              return null;
                            },
                            suffix: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Mostrar contraseña'
                                  : 'Ocultar contraseña',
                              icon: AdaptiveIcon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: colors.subtext,
                                  size: 20),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed:
                                  _isLoading ? null : _showForgotPassword,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('¿Olvidaste tu contraseña?',
                                  style: TextStyle(
                                      color: colors.subtext,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                disabledBackgroundColor:
                                    colors.primary.withValues(alpha: 0.4),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white))
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text('Iniciar sesión',
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700)),
                                        SizedBox(width: 8),
                                        AdaptiveIcon(Icons.arrow_forward_rounded,
                                            size: 20),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text("¿No tienes cuenta? ",
                                  style: TextStyle(
                                      color: colors.subtext, fontSize: 14)),
                              GestureDetector(
                                onTap: _isLoading
                                    ? null
                                    : () => Navigator.push(
                                          context,
                                          PageRouteBuilder(
                                            pageBuilder: (_, __, ___) =>
                                                RegisterScreen(
                                                    isAddingAccount:
                                                        widget.isAddingAccount),
                                            transitionsBuilder:
                                                (_, anim, __, child) =>
                                                    FadeTransition(
                                                        opacity: anim,
                                                        child: child),
                                            transitionDuration: const Duration(
                                                milliseconds: 400),
                                          ),
                                        ),
                                child: Text('Regístrate',
                                    style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscure;
  final bool readOnly;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;

  const _InputField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.focusNode,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscure = false,
    this.readOnly = false,
    this.suffix,
    this.validator,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      readOnly: readOnly,
      keyboardType:
          keyboardType ?? (obscure ? TextInputType.visiblePassword : null),
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      textCapitalization: TextCapitalization.none,
      autocorrect: false,
      enableSuggestions: false,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      style: TextStyle(color: colors.text, fontSize: 15),
      cursorColor: colors.primary,
      decoration: InputDecoration(
        filled: true,
        fillColor: colors.inputBg,
        hintText: hint,
        hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.7)),
        prefixIcon: AdaptiveIcon(icon, color: colors.subtext, size: 22),
        suffixIcon: suffix,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        errorStyle: const TextStyle(
            color: Color(0xFFFF6B6B),
            fontSize: 12,
            fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1.5),
        ),
      ),
    );
  }
}
