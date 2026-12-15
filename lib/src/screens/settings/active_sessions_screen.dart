import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/auth/auth_api.dart';

class ActiveSessionsScreen extends StatefulWidget {
  const ActiveSessionsScreen({super.key});
  @override
  State<ActiveSessionsScreen> createState() => _ActiveSessionsScreenState();
}

class _ActiveSessionsScreenState extends State<ActiveSessionsScreen> {
  late Future<List<Map<String, dynamic>>> _sessions;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sessions = AuthApi.getSessions();
  }

  Future<void> _reload() async {
    final request = AuthApi.getSessions();
    setState(() => _sessions = request);
    try { await request; } catch (_) {}
  }

  Future<void> _revoke(String? id, {bool others = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (others) {
        await AuthApi.revokeOtherSessions();
      } else if (id != null) {
        await AuthApi.revokeSession(id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sesión cerrada')));
        _reload();
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Fecha desconocida';
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$d/$m/${date.year} · $h:$min';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dispositivos conectados')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _sessions,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(snapshot.error.toString(), textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _reload, child: const Text('Reintentar'))])));
            final sessions = snapshot.data ?? const [];
            if (sessions.isEmpty) return const Center(child: Text('No hay sesiones activas'));
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                const Text('Las sesiones que cierres perderán el acceso a tu cuenta.', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 12),
                ...sessions.map((session) {
                  final current = session['is_current'] == true;
                  final name = session['device_name']?.toString().trim();
                  final ip = session['ip_address']?.toString();
                  return Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                    leading: AdaptiveIcon(current ? Icons.phone_iphone_rounded : Icons.devices_rounded),
                    title: Text('${name?.isNotEmpty == true ? name : 'Dispositivo'}${current ? ' · Este dispositivo' : ''}'),
                    subtitle: Text('Última actividad: ${_date(session['last_seen_at'])}${ip?.isNotEmpty == true ? '\nIP: $ip' : ''}'),
                    isThreeLine: ip?.isNotEmpty == true,
                    trailing: current ? const AdaptiveIcon(Icons.check_circle_rounded, color: Colors.green) : IconButton(tooltip: 'Cerrar sesión', onPressed: _busy ? null : () => _revoke(session['id']?.toString()), icon: const AdaptiveIcon(Icons.logout_rounded)),
                  ));
                }),
                if (sessions.any((s) => s['is_current'] != true)) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(onPressed: _busy ? null : () => _revoke(null, others: true), icon: const AdaptiveIcon(Icons.logout), label: const Text('Cerrar las otras sesiones')),
                ],
              ]),
            );
          },
        ),
      );
}
