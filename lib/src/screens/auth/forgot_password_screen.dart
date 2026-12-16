import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String? initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  int _currentStep = 1;
  bool _isLoading = false;
  String? _errorMessage;

  final _emailCtrl = TextEditingController();
  final _providedEmailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _obscurePass1 = true;
  bool _obscurePass2 = true;
  String _resetToken = '';
  String _effectiveEmail = '';
  bool _needsEmail = false;
  String? _detectedUsername;

  int _resendCountdown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailCtrl.text = widget.initialEmail!.trim();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _providedEmailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _resendCountdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _sendCode() async {
    final rawInput = _emailCtrl.text.trim();
    if (rawInput.isEmpty) {
      setState(() => _errorMessage = 'Introduce tu correo o nombre de usuario');
      return;
    }
    final cleanInput = rawInput.startsWith('@') ? rawInput.substring(1) : rawInput;

    String? providedEmail;
    if (_needsEmail) {
      providedEmail = _providedEmailCtrl.text.trim().toLowerCase();
      if (providedEmail.isEmpty || !providedEmail.contains('@') || !providedEmail.contains('.')) {
        setState(() => _errorMessage = 'Introduce un correo electrónico válido');
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    HapticFeedback.lightImpact();
    try {
      final res = await ApiService.sendRecoveryEmail(cleanInput, providedEmail: providedEmail);

      if (!mounted) return;

      if (res['needsEmail'] == true) {
        setState(() {
          _needsEmail = true;
          _detectedUsername = res['username']?.toString() ?? cleanInput;
          _errorMessage = null;
        });
        return;
      }

      if (res['success'] == true) {
        HapticFeedback.mediumImpact();
        _startCountdown();
        final destinationEmail = res['targetEmail']?.toString() ?? providedEmail ?? cleanInput;
        setState(() {
          _effectiveEmail = destinationEmail;
          _currentStep = 2;
          _errorMessage = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res["message"]?.toString() ??
                "Si la cuenta existe, enviaremos un código al correo asociado."),
            backgroundColor: const Color(0xFF00C853),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() => _errorMessage = res['error']?.toString() ?? 'Error al enviar código');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Error de conexión al enviar el código');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _verifyCode() async {
    final targetEmail = _effectiveEmail.isNotEmpty ? _effectiveEmail : _emailCtrl.text.trim();
    final code = _codeCtrl.text.trim();

    if (code.length != 6) {
      setState(() => _errorMessage = 'El código debe tener 6 dígitos');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    HapticFeedback.lightImpact();
    try {
      final res = await ApiService.verifyRecoveryCode(email: targetEmail, code: code);

      if (!mounted) return;

      if (res['success'] == true && res['resetToken'] != null) {
        HapticFeedback.mediumImpact();
        setState(() {
          _resetToken = res['resetToken'];
          _currentStep = 3;
          _errorMessage = null;
        });
      } else {
        setState(() => _errorMessage = res['error']?.toString() ?? 'Código no válido o expirado');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Error de conexión al verificar el código');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final targetEmail = _effectiveEmail.isNotEmpty ? _effectiveEmail : _emailCtrl.text.trim();
    final newPass = _newPassCtrl.text;
    final confirmPass = _confirmPassCtrl.text;

    if (newPass.length < 10) {
      setState(() => _errorMessage = 'La contraseña debe tener al menos 10 caracteres');
      return;
    }

    if (newPass != confirmPass) {
      setState(() => _errorMessage = 'Las contraseñas no coinciden');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    HapticFeedback.mediumImpact();
    try {
      final res = await ApiService.resetPasswordWithCode(
        email: targetEmail,
        resetToken: _resetToken,
        newPassword: newPass,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        HapticFeedback.heavyImpact();
        setState(() {
          _currentStep = 4;
          _errorMessage = null;
        });
      } else {
        setState(() => _errorMessage = res['error']?.toString() ?? 'No se pudo actualizar la contraseña');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Error de conexión al actualizar la contraseña');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  double _calculatePasswordStrength(String pass) {
    if (pass.isEmpty) return 0.0;
    double score = 0.0;
    if (pass.length >= 10) score += 0.3;
    if (pass.length >= 12) score += 0.2;
    if (RegExp(r'[A-Z]').hasMatch(pass)) score += 0.25;
    if (RegExp(r'[0-9]').hasMatch(pass)) score += 0.25;
    return score.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: colors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Recuperar Contraseña',
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildProgressIndicator(colors),
                  const SizedBox(height: 28),
                  if (_currentStep == 1) _buildStep1Email(colors),
                  if (_currentStep == 2) _buildStep2Code(colors),
                  if (_currentStep == 3) _buildStep3NewPassword(colors),
                  if (_currentStep == 4) _buildStep4Success(colors),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressIndicator(AppColors colors) {
    return Row(
      children: [
        _progressDot(1, 'Correo', colors),
        _progressLine(1, colors),
        _progressDot(2, 'Código', colors),
        _progressLine(2, colors),
        _progressDot(3, 'Clave', colors),
      ],
    );
  }

  Widget _progressDot(int step, String label, AppColors colors) {
    final isActive = _currentStep >= step;
    final isCurrent = _currentStep == step;

    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isActive ? colors.primary : colors.inputBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: isCurrent ? colors.primaryLight : (isActive ? colors.primary : colors.border),
              width: 2,
            ),
          ),
          child: Center(
            child: isActive && _currentStep > step
                ? const AdaptiveIcon(Icons.check, size: 16, color: Colors.white)
                : Text(
                    '$step',
                    style: TextStyle(
                      color: isActive ? Colors.white : colors.subtext,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: isCurrent ? colors.text : colors.subtext,
            fontSize: 11,
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _progressLine(int step, AppColors colors) {
    final isPassed = _currentStep > step;
    return Expanded(
      child: Container(
        height: 3,
        margin: const EdgeInsets.only(bottom: 18, left: 6, right: 6),
        decoration: BoxDecoration(
          color: isPassed ? colors.primary : colors.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildStep1Email(AppColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: AdaptiveIcon(Icons.mail_lock_rounded, color: colors.primary, size: 34),
        ),
        const SizedBox(height: 20),
        Text(
          '¿Olvidaste tu contraseña?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _needsEmail
              ? 'Tu cuenta no tiene un correo asignado. Introduce tu correo para enviarte el código de verificación y vincularlo a tu cuenta de Kirux.'
              : 'Introduce tu correo electrónico o tu nombre de usuario de Kirux para recibir un código de verificación de 6 dígitos.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: colors.subtext, height: 1.45),
        ),
        const SizedBox(height: 26),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.text,
          style: TextStyle(color: colors.text, fontSize: 15),
          onChanged: (_) {
            if (_needsEmail) {
              setState(() {
                _needsEmail = false;
                _detectedUsername = null;
              });
            }
          },
          decoration: InputDecoration(
            labelText: 'Usuario o correo',
            hintText: 'ejemplo@correo.com o tu_usuario',
            prefixIcon: AdaptiveIcon(Icons.person_outline_rounded, color: colors.subtext),
            filled: true,
            fillColor: colors.inputBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onSubmitted: (_) => _sendCode(),
        ),
        if (_needsEmail) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdaptiveIcon(Icons.info_outline_rounded, color: Colors.amber, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'La cuenta @${_detectedUsername ?? _emailCtrl.text.trim()} no tiene un correo registrado. Escribe tu correo para recibir el código y asociarlo.',
                    style: TextStyle(color: colors.text, fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _providedEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: colors.text, fontSize: 15),
            decoration: InputDecoration(
              labelText: 'Tu correo para recibir el código',
              hintText: 'tu_correo@ejemplo.com',
              prefixIcon: AdaptiveIcon(Icons.mark_email_unread_outlined, color: colors.primary),
              filled: true,
              fillColor: colors.inputBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onSubmitted: (_) => _sendCode(),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _errorBox(_errorMessage!),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _isLoading ? null : _sendCode,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
          ),
          child: _isLoading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(_needsEmail ? 'Enviar Código al Correo' : 'Enviar Código de Verificación', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _buildStep2Code(AppColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const AdaptiveIcon(Icons.mark_email_read_rounded, color: Color(0xFF6366F1), size: 34),
        ),
        const SizedBox(height: 20),
        Text(
          'Introduce el código de 6 dígitos',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(fontSize: 13.5, color: colors.subtext, height: 1.45),
            children: [
              const TextSpan(text: 'Enviamos el código a '),
              TextSpan(
                text: _effectiveEmail.isNotEmpty ? _effectiveEmail : _emailCtrl.text.trim(),
                style: TextStyle(color: colors.text, fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: '. Revisa tu bandeja de entrada o spam.'),
            ],
          ),
        ),
        const SizedBox(height: 26),
        TextField(
          controller: _codeCtrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.primary,
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: 10,
          ),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            counterText: '',
            hintText: '••••••',
            hintStyle: TextStyle(letterSpacing: 8, color: colors.subtext.withValues(alpha: 0.4)),
            filled: true,
            fillColor: colors.inputBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onChanged: (val) {
            if (val.length == 6) _verifyCode();
          },
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _errorBox(_errorMessage!),
        ],
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _isLoading ? null : _verifyCode,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
          ),
          child: _isLoading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Verificar Código', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: _resendCountdown > 0 ? null : _sendCode,
            child: Text(
              _resendCountdown > 0
                  ? 'Reenviar código en $_resendCountdown s'
                  : '¿No recibiste el correo? Reenviar código',
              style: TextStyle(
                color: _resendCountdown > 0 ? colors.subtext : colors.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3NewPassword(AppColors colors) {
    final strength = _calculatePasswordStrength(_newPassCtrl.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const AdaptiveIcon(Icons.lock_reset_rounded, color: Color(0xFFF59E0B), size: 34),
        ),
        const SizedBox(height: 20),
        Text(
          'Nueva Contraseña',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Elige una contraseña segura y fácil de recordar para acceder a tu cuenta.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: colors.subtext, height: 1.45),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _newPassCtrl,
          obscureText: _obscurePass1,
          style: TextStyle(color: colors.text),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Nueva contraseña',
            prefixIcon: AdaptiveIcon(Icons.lock_outline_rounded, color: colors.subtext),
            suffixIcon: IconButton(
              icon: AdaptiveIcon(_obscurePass1 ? Icons.visibility_off : Icons.visibility, color: colors.subtext),
              onPressed: () => setState(() => _obscurePass1 = !_obscurePass1),
            ),
            filled: true,
            fillColor: colors.inputBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: strength,
            minHeight: 4,
            backgroundColor: colors.border,
            color: strength < 0.4
                ? Colors.redAccent
                : (strength < 0.8 ? Colors.amber : const Color(0xFF00C853)),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _confirmPassCtrl,
          obscureText: _obscurePass2,
          style: TextStyle(color: colors.text),
          decoration: InputDecoration(
            labelText: 'Confirmar nueva contraseña',
            prefixIcon: AdaptiveIcon(Icons.lock_outline_rounded, color: colors.subtext),
            suffixIcon: IconButton(
              icon: AdaptiveIcon(_obscurePass2 ? Icons.visibility_off : Icons.visibility, color: colors.subtext),
              onPressed: () => setState(() => _obscurePass2 = !_obscurePass2),
            ),
            filled: true,
            fillColor: colors.inputBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onSubmitted: (_) => _resetPassword(),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _errorBox(_errorMessage!),
        ],
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _isLoading ? null : _resetPassword,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
          ),
          child: _isLoading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Actualizar Contraseña', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _buildStep4Success(AppColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: const BoxDecoration(
            color: Color(0xFF00C853),
            shape: BoxShape.circle,
          ),
          child: const AdaptiveIcon(Icons.check_rounded, color: Colors.white, size: 44),
        ),
        const SizedBox(height: 24),
        Text(
          '¡Contraseña Actualizada!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tu contraseña ha sido restablecida correctamente. Ya puedes iniciar sesión en Kirux con tu nueva clave.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: colors.subtext, height: 1.45),
        ),
        const SizedBox(height: 32),
        ElevatedButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
          ),
          child: const Text('Volver a Iniciar Sesión', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _errorBox(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const AdaptiveIcon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
