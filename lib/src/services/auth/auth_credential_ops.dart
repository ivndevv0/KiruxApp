part of 'auth_service.dart';

extension AuthCredentialOperations on AuthService {
  Future<bool> login(String email, String password) async {
    try {
      final data = await AuthApi.login(email, password);
      if (data?['two_factor_required'] == true ||
          data?['requires_2fa'] == true) {
        final rawUser = data?['user'];
        final user = rawUser is Map
            ? Map<String, dynamic>.from(rawUser)
            : <String, dynamic>{};
        pendingChallenge =
            (data?['challengeToken'] ?? data?['challenge'])?.toString();
        pendingUserId =
            (user['id'] ?? data?['userId'] ?? data?['user_id'])?.toString();
        if (pendingUserId != null && pendingUserId!.isNotEmpty) {
          user['id'] ??= pendingUserId;
          pendingLoginUser = user;
        }
        if (pendingChallenge == null ||
            pendingUserId == null ||
            pendingUserId!.isEmpty) {
          throw const AuthException('Desafío 2FA inválido');
        }
        return true;
      }
      cancelPendingLogin();
      final session = data?['session'] as Map<String, dynamic>?;
      final userRaw = data?['user'] as Map<String, dynamic>?;
      if (session == null || userRaw == null) return false;

      final profile = await _hydrateProfile(userRaw, session);
      await _applySession(session, profile);
      // A valid API login must not be presented as a credential/network failure
      // because the optional multi-account registry could not be written.
      await _syncCurrentAccountSafely();
      final uid = currentUserId;
      if (uid != null) {
        try {
          await PushNotificationService.onUserLoggedIn(uid);
        } catch (e) {
          debugPrint(
              '[AuthService] post-login notification setup failed: ${e.runtimeType}');
        }
      }
      return true;
    } on NeedsPasswordSetupException {
      rethrow;
    } on AuthException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthService] login error: $e');
      throw const AuthException('Error de conexión con el servidor');
    }
  }

  Future<bool> completeSecondFactor(String code) async {
    final challenge = pendingChallenge;
    if (challenge == null) return false;
    final data = await AuthApi.completeSecondFactor(challenge, code);
    if (data == null) return false;
    final rawSession = data['session'];
    if (rawSession is! Map) return false;
    final session = Map<String, dynamic>.from(rawSession);
    final rawUser = data['user'];
    final user = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : Map<String, dynamic>.from(pendingLoginUser ?? <String, dynamic>{});
    user['id'] ??= data['userId']?.toString() ?? pendingUserId;
    if ((user['id']?.toString() ?? '').isEmpty) return false;
    final profile = await _hydrateProfile(user, session);
    await _applySession(session, profile);
    cancelPendingLogin();
    await _syncCurrentAccount();
    final uid = currentUserId;
    if (uid != null) await PushNotificationService.onUserLoggedIn(uid);
    notifyAuthChanged();
    return true;
  }

  Future<Map<String, dynamic>> _hydrateProfile(
    Map<String, dynamic>? fallback,
    Map<String, dynamic> session,
  ) async {
    final profile = Map<String, dynamic>.from(fallback ?? <String, dynamic>{});
    final userId = profile['id']?.toString() ?? '';
    final access = session['access_token']?.toString();
    if (userId.isEmpty || access == null || access.isEmpty) return profile;
    final fetched = await AuthApi.fetchProfile(userId, access);
    if (fetched != null) profile.addAll(fetched);
    if ((profile['email']?.toString() ?? '').isEmpty &&
        fallback?['email'] != null) {
      profile['email'] = fallback!['email'];
    }
    return profile;
  }

  Future<void> _applySession(
      Map<String, dynamic> session, Map<String, dynamic> profile) async {
    final access = session['access_token']?.toString() ??
        session['accessToken']?.toString();
    final refresh = session['refresh_token']?.toString() ??
        session['refreshToken']?.toString();
    if (access == null || access.isEmpty) {
      throw const AuthException(
          'La respuesta de inicio de sesión no contiene una sesión válida');
    }
    _session = {
      'access_token': access,
      'refresh_token': refresh,
      'token_type': session['token_type'] ?? 'Bearer',
      if (profile['id'] != null) 'user_id': profile['id'].toString(),
    };
    _profile = profile;
    try {
      // writePair persists both tokens securely and the profile; avoid writing
      // the same credentials twice, which can fail on devices with a damaged
      // Android Keystore entry.
      await AuthSessionStore.writePair(_session!, profile);
    } catch (e) {
      debugPrint('[AuthService] session persistence failed: ${e.runtimeType}');
      _session = null;
      _profile = null;
      try {
        await AuthSessionStore.clearAll();
      } catch (_) {}
      throw const AuthException(
          'No se pudo guardar la sesión de forma segura en este dispositivo. Inténtalo de nuevo.');
    }

    final uid = profile['id']?.toString();
    final email = profile['email']?.toString() ?? '';
    if (uid != null && isRealEmail(email)) {
      try {
        await AuthSessionStore.writeLinkedEmail(uid, email);
      } catch (e) {
        debugPrint(
            '[AuthService] linked email persistence failed: ${e.runtimeType}');
      }
    }
  }

  Future<void> _syncCurrentAccountSafely() async {
    try {
      await _syncCurrentAccount();
    } catch (e) {
      debugPrint('[AuthService] saved-account sync failed: ${e.runtimeType}');
    }
  }

  Future<void> _syncCurrentAccount() async {
    final uid = currentUserId;
    if (uid == null) return;
    final profile = _profile;
    await _accounts.record(
      userId: uid,
      email: profile?['email']?.toString(),
      refreshToken: _session?['refresh_token']?.toString(),
      username: profile?['username']?.toString(),
      fullName: profile?['full_name']?.toString(),
      avatarUrl: profile?['avatar_url']?.toString(),
    );
  }

  Future<bool> setPassword(
      {required String newPassword, String? userId, String? email}) async {
    try {
      final session = await AuthApi.setPassword(
          newPassword: newPassword, userId: userId, email: email);
      if (session == null) return false;
      final profile = await _hydrateProfile(session.user, session.session);
      await _applySession(session.session, profile);
      await _syncCurrentAccount();
      final uid = currentUserId;
      if (uid != null) await PushNotificationService.onUserLoggedIn(uid);
      notifyAuthChanged();
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthService] setPassword error: $e');
      return false;
    }
  }

  Future<String?> register(
    String fullName,
    String email,
    String password, {
    String? username,
    String? birthDate,
    String? phone,
  }) async {
    try {
      final result = await AuthApi.register(
        fullName: fullName,
        email: email,
        password: password,
        username: username,
        birthDate: birthDate,
        phone: phone,
      );
      if (result.error != null) return result.error;

      final session = result.session;
      if (session == null) return 'Error al crear la cuenta';

      final profile = await _hydrateProfile(result.user, session);
      await _applySession(session, profile);
      await _syncCurrentAccount();
      final uid = currentUserId;
      if (uid != null) await PushNotificationService.onUserLoggedIn(uid);
      notifyAuthChanged();
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthService] register error: $e');
      return 'Error al registrarse';
    }
  }
}
