import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../theme/app_theme.dart';

class KField extends StatelessWidget {
  final TextEditingController ctrl;
  final String label, hint;
  final IconData icon;
  final TextInputType type;
  final bool isDark, obscure;
  final VoidCallback? onToggleObscure;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;

  const KField({
    super.key,
    required this.ctrl, required this.label, required this.hint,
    required this.icon, this.isDark = false,
    this.type = TextInputType.text, this.obscure = false,
    this.onToggleObscure, this.onSubmitted, this.onChanged, this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fill = colors.inputBg;
    final border = colors.border;
    final text = colors.text;
    return TextFormField(
      controller: ctrl,
      keyboardType: type,
      obscureText: obscure,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      style: TextStyle(fontSize: 15, color: text),
      cursorColor: colors.primary,
      decoration: InputDecoration(
        labelText: label, hintText: hint,
        hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.7), fontSize: 14),
        labelStyle: TextStyle(color: colors.subtext, fontSize: 14),
        prefixIcon: AdaptiveIcon(icon, color: colors.primary, size: 20),
        suffixIcon: onToggleObscure != null
            ? IconButton(
                icon: AdaptiveIcon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: colors.subtext, size: 20),
                onPressed: onToggleObscure)
            : null,
        filled: true, fillColor: fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: colors.primary, width: 1.8)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.red)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.red, width: 1.8)),
      ),
    );
  }
}

class KButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback onTap;
  const KButton({super.key, required this.label, required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          disabledBackgroundColor: colors.primary.withValues(alpha: 0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: loading
            ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
      ),
    );
  }
}

class KLegalLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const KLegalLink(this.label, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Text(label, style: TextStyle(fontSize: 12, color: colors.subtext)),
    );
  }
}

class KDot extends StatelessWidget {
  const KDot({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(width: 3, height: 3,
          decoration: BoxDecoration(color: colors.subtext.withValues(alpha: 0.5), shape: BoxShape.circle)),
    );
  }
}
