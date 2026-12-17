import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../home/home_screen.dart';

class MaintenanceScreen extends StatefulWidget {
  final String message;
  const MaintenanceScreen({super.key, required this.message});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  bool _checking = false;
  late String _currentMessage;

  @override
  void initState() {
    super.initState();
    _currentMessage = widget.message.trim().isNotEmpty
        ? widget.message.trim()
        : 'Estamos realizando mejoras en Kirux. Volveremos en breve.';
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    try {
      final auth = AuthService.instance;
      if (auth != null && auth.canBypassMaintenance) {
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        }
        return;
      }
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) return;
      final profile = await ApiService.getProfile(uid);
      final canBypass = profile.canBypassMaintenance ||
          profile.isMod ||
          profile.isDev ||
          profile.isCeo ||
          profile.isAdmin ||
          profile.isStaff;
      if (mounted && canBypass) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (_) {}
  }

  Future<void> _recheckStatus() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final status = await ApiService.checkMaintenanceMode();
      if (!mounted) return;
      if (status['enabled'] != true) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
        return;
      }
      final nextMsg = status['message']?.toString().trim() ?? '';
      if (nextMsg.isNotEmpty) {
        setState(() => _currentMessage = nextMsg);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/maintenance_crystal.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.45),
                  Colors.black.withValues(alpha: 0.65),
                  Colors.black.withValues(alpha: 0.92),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
                        decoration: BoxDecoration(
                          color: const Color(0xFF060807).withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: const Color(0xFF10D466).withValues(alpha: 0.30),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipOval(
                              child: Image.asset(
                                'assets/images/logo.png',
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const AdaptiveIcon(
                                  Icons.build_rounded,
                                  color: Color(0xFF10D466),
                                  size: 40,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Estamos en mantenimiento',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _currentMessage,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.76),
                                fontSize: 14.5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 26),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                onPressed: _checking ? null : _recheckStatus,
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF10D466),
                                  foregroundColor: const Color(0xFF021208),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: _checking
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Color(0xFF021208),
                                        ),
                                      )
                                    : const Text(
                                        'Comprobar de nuevo',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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
