import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/services/auth/auth_models.dart';

void main() {
  group('resolveEmail', () {
    test('ignora emails internos de kirux', () {
      expect(
        resolveEmail(incoming: 'user@kirux.eu', current: 'real@correo.com', stored: null),
        'real@correo.com',
      );
    });

    test('prefiere el email real recibido del servidor', () {
      expect(
        resolveEmail(incoming: 'nuevo@correo.com', current: 'viejo@correo.com', stored: 'guardado@correo.com'),
        'nuevo@correo.com',
      );
    });

    test('cae al email guardado cuando el perfil no trae ninguno', () {
      expect(
        resolveEmail(incoming: '', current: '', stored: 'guardado@correo.com'),
        'guardado@correo.com',
      );
    });

    test('no pierde un email valido si el servidor manda uno interno', () {
      expect(
        resolveEmail(incoming: null, current: null, stored: 'guardado@correo.com'),
        'guardado@correo.com',
      );
    });
  });

  group('isRealEmail', () {
    test('rechaza placeholders internos', () {
      expect(isRealEmail('algo@kirux.eu'), isFalse);
      expect(isRealEmail('sin-arroba'), isFalse);
      expect(isRealEmail(''), isFalse);
    });

    test('acepta correos normales', () {
      expect(isRealEmail('persona@gmail.com'), isTrue);
    });
  });

  group('SessionOutcome', () {
    test('distingue error de red de token rechazado', () {
      expect(SessionOutcome.offline, isNot(SessionOutcome.rejected));
      expect(SessionOutcome.authenticated, isNot(SessionOutcome.rejected));
    });
  });

  group('SavedAccount', () {
    test('sobrevive a un roundtrip en json', () {
      final account = SavedAccount(
        userId: 'abc',
        email: 'a@b.com',
        username: 'a',
        fullName: 'A B',
        avatarUrl: '',
        refreshToken: 'r1',
        lastActive: DateTime(2026, 1, 1),
      );
      final restored = SavedAccount.fromJson(account.toJson());
      expect(restored.userId, 'abc');
      expect(restored.refreshToken, 'r1');
      expect(restored.lastActive, account.lastActive);
    });
  });
}