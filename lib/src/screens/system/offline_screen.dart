import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/api/api_service.dart';

class OfflineScreen extends StatefulWidget {
  final VoidCallback? onReconnected;
  final bool popOnReconnect;

  const OfflineScreen({
    super.key,
    this.onReconnected,
    this.popOnReconnect = false,
  });

  static bool _isShowing = false;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onReconnected,
  }) async {
    if (_isShowing) return;
    _isShowing = true;
    try {
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => OfflineScreen(
          onReconnected: onReconnected,
          popOnReconnect: true,
        ),
      );
    } finally {
      _isShowing = false;
    }
  }

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  bool _checking = false;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _autoTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => unawaited(_checkConnection(silent: true)),
    );
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkConnection({bool silent = false}) async {
    if (_checking) return;
    if (!silent && mounted) {
      setState(() => _checking = true);
    }
    try {
      final online = await ApiService.hasNetworkConnection();
      if (!mounted) return;
      if (online) {
        _autoTimer?.cancel();
        widget.onReconnected?.call();
        if (widget.popOnReconnect && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        return;
      }
    } catch (_) {
    } finally {
      if (!silent && mounted) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/offline_crystal.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/images/maintenance_crystal.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: Colors.black),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.5, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: 0.34),
                    Colors.black.withValues(alpha: 0.58),
                    Colors.black.withValues(alpha: 0.90),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 32,
                  ),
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
                              Icons.wifi_off_rounded,
                              color: Color(0xFF10D466),
                              size: 44,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Estás sin conexión',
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
                          'Comprueba tu conexión a internet para volver a cargar Kirux.',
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
                            onPressed: _checking
                                ? null
                                : () => _checkConnection(silent: false),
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
                                    'Reintentar',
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
      ),
    );
  }
}
