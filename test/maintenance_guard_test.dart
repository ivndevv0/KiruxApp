import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kirux/src/services/auth/auth_service.dart';
import 'package:kirux/src/widgets/common/maintenance_guard.dart';

class FakeAuth extends ChangeNotifier implements AuthService {
  bool staff = false;
  @override
  bool get canBypassMaintenance => staff;
  @override
  bool get isAuthenticated => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
      'maintenance blocks an already open route and restores it without restart',
      (tester) async {
    var enabled = false;
    var fail = false;
    final auth = FakeAuth();
    await tester.pumpWidget(ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: MaterialApp(
          builder: (_, child) => MaintenanceGuard(
              loadStatus: () async {
                if (fail) throw Exception('offline');
                return {'enabled': enabled, 'message': 'Mejoras'};
              },
              child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const Scaffold(
                                  body: Text('Detalle abierto')))),
                      child: const Text('Abrir')))),
        )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle abierto'), findsOneWidget);
    enabled = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Estamos en mantenimiento'), findsOneWidget);
    expect(find.text('Detalle abierto'), findsNothing);
    fail = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Estamos en mantenimiento'), findsOneWidget);
    auth.staff = true;
    auth.notifyListeners();
    await tester.pump();
    expect(find.text('Detalle abierto'), findsOneWidget);
    auth.staff = false;
    auth.notifyListeners();
    await tester.pump();
    fail = false;
    enabled = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Estamos en mantenimiento'), findsNothing);
    expect(find.text('Detalle abierto'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
}
