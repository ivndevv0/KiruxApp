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
      final status = await ApiService.getMaintenanceStatus();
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
                stops: const [0.0, 0.5, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.38),
                  Colors.black.withValues(alpha: 0.62),
                  Colors.black.withValues(alpha: 0.90),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/favicon.png',
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const AdaptiveIcon(
                            Icons.build_rounded,
                            color: Color(0xFF10D466),
                            size: 44,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Estamos en mantenimiento',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          height: 1.15,
                          shadows: [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 16,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _currentMessage,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.84),
                          fontSize: 15,
                          height: 1.5,
                          shadows: const [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 12,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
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
                                    fontSize: 15,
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
        ],
      ),
    );
  }
}
