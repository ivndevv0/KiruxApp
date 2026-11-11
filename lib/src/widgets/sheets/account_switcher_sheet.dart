import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../screens/auth/login_screen.dart';

class AccountSwitcherSheet extends StatefulWidget {
  const AccountSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AccountSwitcherSheet(),
    );
  }

  @override
  State<AccountSwitcherSheet> createState() => _AccountSwitcherSheetState();
}

class _AccountSwitcherSheetState extends State<AccountSwitcherSheet> {
  String? _switchingUserId;

  Future<void> _handleSwitch(SavedAccount account) async {
    final auth = Provider.of<AuthService>(context, listen: false);
    if (auth.currentUserId == account.userId) {
      Navigator.pop(context);
      return;
    }

    setState(() => _switchingUserId = account.userId);
    HapticFeedback.mediumImpact();

    try {
      final success = await auth.switchAccount(account);
      if (!mounted) return;

      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cambiado a @${account.username}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF00C853),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('La sesión de @${account.username} expiró. Inicia sesión nuevamente.'),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LoginScreen(initialEmail: account.email, isAddingAccount: true),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cambiar de cuenta: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _switchingUserId = null);
    }
  }

  Future<void> _handleDeleteAccount(SavedAccount account) async {
    final colors = AppColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.cardElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          '¿Eliminar cuenta de este dispositivo?',
          style: TextStyle(color: colors.text, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          'Se desvinculará @${account.username} de la lista rápida en este móvil. Podrás volver a iniciar sesión cuando quieras.',
          style: TextStyle(color: colors.subtext, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: colors.subtext)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final auth = Provider.of<AuthService>(context, listen: false);
      await auth.removeSavedAccount(account.userId);
      if (mounted && auth.savedAccounts.isEmpty) {
        Navigator.pop(context);
      }
    }
  }

  void _handleAddAccount() {
    final auth = Provider.of<AuthService>(context, listen: false);
    if (!auth.canAddAccount) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text('Límite alcanzado: máximo 3 cuentas por dispositivo.'),
              ),
            ],
          ),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginScreen(isAddingAccount: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = Provider.of<AuthService>(context);
    final currentUid = auth.currentUserId;
    final saved = auth.savedAccounts;
    final count = saved.length;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: colors.border.withValues(alpha: 0.5), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.swap_horiz_rounded, color: colors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Cambiar de cuenta',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: colors.text,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: count >= AuthService.maxAccounts
                          ? Colors.orange.withValues(alpha: 0.15)
                          : colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: count >= AuthService.maxAccounts
                            ? Colors.orange.withValues(alpha: 0.3)
                            : colors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '$count / ${AuthService.maxAccounts} cuentas',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: count >= AuthService.maxAccounts ? Colors.orange : colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (saved.isEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No hay otras cuentas guardadas',
                      style: TextStyle(color: colors.subtext, fontSize: 14),
                    ),
                  ),
                ),
              ] else ...[
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: saved.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = saved[index];
                    final isActive = item.userId == currentUid;
                    final isSwitching = _switchingUserId == item.userId;

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: isSwitching || _switchingUserId != null
                            ? null
                            : () => _handleSwitch(item),
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isActive
                                ? colors.primary.withValues(alpha: 0.1)
                                : colors.inputBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isActive
                                  ? colors.primary.withValues(alpha: 0.6)
                                  : colors.border.withValues(alpha: 0.4),
                              width: isActive ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: colors.primary.withValues(alpha: 0.2),
                                    backgroundImage: item.avatarUrl.isNotEmpty
                                        ? NetworkImage(item.avatarUrl)
                                        : null,
                                    child: item.avatarUrl.isEmpty
                                        ? Text(
                                            item.username.isNotEmpty
                                                ? item.username[0].toUpperCase()
                                                : 'K',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16,
                                              color: colors.primary,
                                            ),
                                          )
                                        : null,
                                  ),
                                  if (isActive)
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF00C853),
                                          shape: BoxShape.circle,
                                          border: Border.all(color: colors.cardElevated, width: 2),
                                        ),
                                      ),
                                    ),
                                ],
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
                                            item.fullName.isNotEmpty ? item.fullName : item.username,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: colors.text,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isActive) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF00C853).withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Activa',
                                              style: TextStyle(
                                                color: Color(0xFF00C853),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '@${item.username}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: colors.subtext,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),

                              if (isSwitching) ...[
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: colors.primary,
                                  ),
                                ),
                              ] else if (!isActive) ...[
                                IconButton(
                                  icon: Icon(Icons.close_rounded, size: 18, color: colors.subtext.withValues(alpha: 0.7)),
                                  tooltip: 'Desvincular',
                                  onPressed: () => _handleDeleteAccount(item),
                                ),
                                Icon(Icons.arrow_forward_ios_rounded, size: 14, color: colors.primary),
                              ] else ...[
                                Icon(Icons.check_rounded, color: colors.primary, size: 22),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 16),

              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _handleAddAccount,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: auth.canAddAccount
                          ? colors.primary.withValues(alpha: 0.12)
                          : colors.inputBg.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: auth.canAddAccount
                            ? colors.primary.withValues(alpha: 0.3)
                            : colors.border.withValues(alpha: 0.3),
                        style: auth.canAddAccount ? BorderStyle.solid : BorderStyle.solid,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 18,
                          color: auth.canAddAccount ? colors.primary : colors.subtext,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          auth.canAddAccount
                              ? 'Añadir otra cuenta ($count/3)'
                              : 'Límite de 3 cuentas alcanzado',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: auth.canAddAccount ? colors.primary : colors.subtext,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
