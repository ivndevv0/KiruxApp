import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';

/// Lives above the Navigator, so dialogs, the tutorial and pushed routes cannot
/// hide the maintenance gate. Failed requests preserve the last known state.
class MaintenanceGuard extends StatefulWidget {
  final Widget child;
  final Future<Map<String, dynamic>> Function()? loadStatus;
  final Duration interval;
  const MaintenanceGuard(
      {super.key,
      required this.child,
      this.loadStatus,
      this.interval = const Duration(seconds: 5)});
  @override
  State<MaintenanceGuard> createState() => _MaintenanceGuardState();
}

class _MaintenanceGuardState extends State<MaintenanceGuard>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _enabled = false;
  bool _checking = false;
  bool _staffAccess = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
    _timer = Timer.periodic(widget.interval, (_) => _check());
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final status =
          await (widget.loadStatus ?? ApiService.getMaintenanceStatus)();
      if (mounted)
        setState(() {
          _enabled = status['enabled'] == true;
          _message = status['message']?.toString() ?? '';
        });
    } catch (_) {
      // Do not unlock an active maintenance gate on a network failure.
    } finally {
      _checking = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final blocked = _enabled &&
        !auth.canBypassMaintenance &&
        !(_staffAccess && !auth.isAuthenticated);
    return Stack(fit: StackFit.expand, children: [
      Visibility(visible: !blocked, maintainState: true, child: widget.child),
      if (blocked)
        PopScope(
          canPop: false,
          child: Material(
              color: Colors.black,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/images/maintenance_crystal.jpg',
                    fit: BoxFit.cover, excludeFromSemantics: true),
                const ColoredBox(color: Color(0xB3000000)),
                SafeArea(
                    child: Center(
                        child: SingleChildScrollView(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset('assets/images/favicon.png',
                                    width: 64,
                                    height: 64,
                                    semanticLabel: 'Kirux'),
                                const SizedBox(height: 24),
                                const Text('Estamos en mantenimiento',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 16),
                                Text(
                                    _message.isEmpty
                                        ? 'Estamos realizando mejoras en Kirux. Volveremos en breve.'
                                        : _message,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 16)),
                                const SizedBox(height: 24),
                                TextButton(
                                    onPressed: _check,
                                    child: const Text('Comprobar de nuevo')),
                                if (!auth.isAuthenticated)
                                  TextButton(
                                      onPressed: () =>
                                          setState(() => _staffAccess = true),
                                      child: const Text('Acceso equipo')),
                              ],
                            )))),
              ])),
        ),
    ]);
  }
}
