import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../widgets/auth/auth_widgets.dart';
import '../../theme/app_theme.dart';
import '../system/legal_screen.dart';
import 'onboarding_screen.dart';

class RegisterScreen extends StatefulWidget {
  final bool isAddingAccount;
  const RegisterScreen({super.key, this.isAddingAccount = false});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  static final RegExp _emailRegex = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _obscure = true;
  bool _obscureConfirm = true;
  String? _errorMsg;
  DateTime? _birthDate;
  bool _usernameTouched = false;
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnim =
        CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
            .animate(CurvedAnimation(
                parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward();

    _nameCtrl.addListener(() {
      if (!_usernameTouched) {
        final clean = _nameCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
        if (clean.isNotEmpty) {
          _usernameCtrl.text = clean.substring(0, clean.length.clamp(0, 20));
        }
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year - 13, now.month, now.day),
      helpText: 'Fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    final now = DateTime.now();
    final birthDateToUse = _birthDate ?? DateTime(now.year - 18, now.month, now.day);
    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    final auth = Provider.of<AuthService>(context, listen: false);
    final birthDateStr = birthDateToUse.toIso8601String().substring(0, 10);
    final chosenUser = _usernameCtrl.text.trim().replaceAll('@', '');
    final error = await auth.register(
      _nameCtrl.text.trim(),
      _emailCtrl.text.trim(),
      _passCtrl.text,
      username: chosenUser.isNotEmpty ? chosenUser : null,
      birthDate: birthDateStr,
      phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
    );
    if (!mounted) return;
    setState(() => _loading = false);

    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('¡Cuenta creada!'),
        backgroundColor: Color(0xFF00C853),
        behavior: SnackBarBehavior.floating,
      ));
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) {
        await Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const OnboardingScreen()),
          (route) => false,
        );
      }
    } else {
      setState(() => _errorMsg = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        children: [
          Positioned(
            top: -60, left: -60,
            child: Container(
              width: 220, height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  colors.primary.withValues(alpha: 0.15),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: 28, vertical: 16),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: colors.border),
                              boxShadow: colors.cardShadow,
                            ),
                            child: AdaptiveIcon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 16,
                                color: colors.text),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Column(children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00C853).withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset(
                              'assets/images/favicon.png',
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('KIRUX',
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: colors.primary,
                                letterSpacing: 6)),
                        const SizedBox(height: 4),
                        Text('Crear cuenta',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: colors.text,
                            )),
                        const SizedBox(height: 4),
                        Text('Únete a la comunidad Kirux',
                            style: TextStyle(
                              fontSize: 14,
                              color: colors.subtext,
                            )),
                      ]),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                              color: colors.border),
                          boxShadow: colors.cardShadow,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              KField(
                                ctrl: _nameCtrl,
                                label: 'Nombre completo',
                                hint: 'Tu nombre',
                                icon: Icons.person_outline_rounded,
                                validator: (v) => v == null ||
                                        v.trim().isEmpty
                                    ? 'Campo requerido'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              KField(
                                ctrl: _usernameCtrl,
                                label: 'Nombre de usuario (@)',
                                hint: 'ej: juandev',
                                icon: Icons.alternate_email_rounded,
                                onChanged: (_) => _usernameTouched = true,
                                validator: (v) {
                                  final val = (v ?? '').trim().replaceAll('@', '');
                                  if (val.isEmpty) return 'Campo requerido';
                                  if (val.length < 3) return 'Mínimo 3 caracteres';
                                  if (val.length > 25) return 'Máximo 25 caracteres';
                                  if (!RegExp(r'^[a-z0-9_]+$', caseSensitive: false).hasMatch(val)) {
                                    return 'Solo letras, números y guiones bajos';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              KField(
                                ctrl: _emailCtrl,
                                label: 'Email',
                                hint: 'tu@email.com',
                                icon: Icons.mail_outline_rounded,
                                type: TextInputType.emailAddress,
                                validator: (v) {
                                  final val = (v ?? '').trim();
                                  if (val.isEmpty) return 'Campo requerido';
                                  if (!_emailRegex.hasMatch(val)) return 'Email no válido';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              KField(
                                ctrl: _phoneCtrl,
                                label: 'Número de teléfono',
                                hint: 'ej: +34 600 000 000',
                                icon: Icons.phone_outlined,
                                type: TextInputType.phone,
                              ),
                              const SizedBox(height: 12),
                              KField(
                                ctrl: _passCtrl,
                                label: 'Contraseña',
                                hint: '••••••••',
                                icon: Icons.lock_outline_rounded,
                                obscure: _obscure,
                                onToggleObscure: () => setState(
                                    () => _obscure = !_obscure),
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Campo requerido';
                                  }
                                  if (v.length < 10) {
                                    return 'Mínimo 10 caracteres';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              KField(
                                ctrl: _confirmCtrl,
                                label: 'Confirmar contraseña',
                                hint: '••••••••',
                                icon: Icons.lock_outline_rounded,
                                obscure: _obscureConfirm,
                                onToggleObscure: () => setState(() =>
                                    _obscureConfirm = !_obscureConfirm),
                                onSubmitted: (_) => _register(),
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Campo requerido';
                                  }
                                  if (v != _passCtrl.text) {
                                    return 'Las contraseñas no coinciden';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              InkWell(
                                onTap: _pickBirthDate,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: colors.inputBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: colors.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      AdaptiveIcon(Icons.calendar_today_rounded, size: 18,
                                          color: colors.subtext),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          _birthDate != null
                                              ? '${_birthDate!.day.toString().padLeft(2, '0')}/${_birthDate!.month.toString().padLeft(2, '0')}/${_birthDate!.year}'
                                              : 'Fecha de nacimiento *',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: _birthDate != null
                                                ? colors.text
                                                : colors.subtext.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_errorMsg != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.red.withValues(alpha: 0.1),
                                    borderRadius:
                                        BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Colors.red
                                            .withValues(alpha: 0.3)),
                                  ),
                                  child: Row(children: [
                                    const AdaptiveIcon(
                                        Icons.error_outline_rounded,
                                        color: Colors.red,
                                        size: 16),
                                    const SizedBox(width: 8),
                                    Expanded(
                                        child: Text(_errorMsg!,
                                            style: const TextStyle(
                                                color: Colors.red,
                                                fontSize: 13))),
                                  ]),
                                ),
                              ],
                              const SizedBox(height: 20),
                              KButton(
                                  label: 'Crear mi cuenta',
                                  loading: _loading,
                                  onTap: _register),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: TextStyle(
                                fontSize: 14,
                                color: colors.subtext),
                            children: [
                              const TextSpan(text: '¿Ya tienes cuenta? '),
                              TextSpan(
                                  text: 'Inicia sesión',
                                  style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            KLegalLink(
                                'Términos',
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const TermsScreen()))),
                            const KDot(),
                            KLegalLink(
                                'Privacidad',
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const PrivacyScreen()))),
                            const KDot(),
                            KLegalLink(
                                'Normas',
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const CommunityGuidelinesScreen()))),
                            const KDot(),
                            KLegalLink(
                                'Cookies',
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const CookiesScreen()))),
                          ]),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
