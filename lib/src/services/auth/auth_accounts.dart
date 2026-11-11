import 'auth_models.dart';
import 'auth_session_store.dart';

class AccountRegistry {
  List<SavedAccount> _accounts = [];
  static const int maxAccounts = 3;

  List<SavedAccount> get all => List.unmodifiable(_accounts);
  bool get canAddMore => _accounts.length < maxAccounts;

  Future<void> load() async {
    _accounts = await AuthSessionStore.readAccounts();
    if (_accounts.length > maxAccounts) {
      _accounts = _accounts.take(maxAccounts).toList();
    }
  }

  Future<void> _persist() => AuthSessionStore.writeAccounts(_accounts);

  Future<void> record({
    required String userId,
    required String? email,
    required String? refreshToken,
    String? username,
    String? fullName,
    String? avatarUrl,
  }) async {
    final index = _accounts.indexWhere((a) => a.userId == userId);
    final storedEmail = index != -1 ? _accounts[index].email : '';
    final resolved = resolveEmail(
        incoming: email, current: storedEmail, stored: storedEmail);
    final resolvedUsername = (username?.isNotEmpty ?? false)
        ? username!
        : (resolved.contains('@')
            ? resolved.split('@').first
            : userId.substring(0, userId.length < 8 ? userId.length : 8));
    final entry = SavedAccount(
      userId: userId,
      email: resolved,
      username: resolvedUsername,
      fullName: (fullName?.isNotEmpty ?? false) ? fullName! : resolvedUsername,
      avatarUrl: avatarUrl ?? '',
      refreshToken:
          refreshToken ?? (index != -1 ? _accounts[index].refreshToken : null),
      lastActive: DateTime.now(),
    );

    if (index != -1) {
      _accounts[index] = entry;
    } else {
      if (!canAddMore) {
        _accounts.sort((a, b) => a.lastActive.compareTo(b.lastActive));
        _accounts.removeAt(0);
      }
      _accounts.add(entry);
    }

    _accounts.sort((a, b) => b.lastActive.compareTo(a.lastActive));
    await _persist();
  }

  Future<void> remove(String userId) async {
    _accounts.removeWhere((a) => a.userId == userId);
    await _persist();
  }

  SavedAccount? byId(String userId) {
    final index = _accounts.indexWhere((a) => a.userId == userId);
    return index == -1 ? null : _accounts[index];
  }
}
