part of 'auth_service.dart';

extension AuthAccountOperations on AuthService {
  Future<bool> switchAccount(SavedAccount target) async {
    if (currentUserId == target.userId) return true;
    final refreshToken = target.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return false;

    final session =
        await AuthApi.switchAccountSession(target.userId, refreshToken);
    if (session == null) return false;

    var profile = <String, dynamic>{
      'id': target.userId,
      'email': target.email,
      'username': target.username,
    };
    final access = session['access_token']?.toString();
    if (access != null && access.isNotEmpty) {
      final fetched = await AuthApi.fetchProfile(target.userId, access);
      if (fetched != null) {
        profile = fetched;
        final current = profile['email']?.toString() ?? '';
        if (!isRealEmail(current) && isRealEmail(target.email)) {
          profile['email'] = target.email;
        }
      }
    }

    await _applySession(session, profile);
    await _syncCurrentAccount();
    final uid = currentUserId;
    if (uid != null) await PushNotificationService.onUserLoggedIn(uid);
    notifyAuthChanged();
    return true;
  }

  Future<void> removeAccount(String userId) async {
    await _accounts.remove(userId);
    notifyAuthChanged();
  }

  Future<void> removeSavedAccount(String userId) async {
    await _accounts.remove(userId);
    if (currentUserId == userId) {
      final remaining = _accounts.all;
      if (remaining.isNotEmpty) {
        await switchAccount(remaining.first);
      } else {
        await logout();
      }
    } else {
      notifyAuthChanged();
    }
  }

  Future<void> sendPasswordReset(String email) async {
    if (kDebugMode) {
      debugPrint('[AuthService] sendPasswordReset not implemented for: $email');
    }
  }

  Future<void> resetPassword(String email) => sendPasswordReset(email);
}
