import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../notifications/push_notification_service.dart';
import '../../screens/auth/login_screen.dart';
import 'auth_accounts.dart';
import 'auth_api.dart';
import 'auth_models.dart';
import 'auth_session_store.dart';
import 'auth_token_refresh.dart';
import 'secure_storage_service.dart';

export 'auth_models.dart';

part 'auth_account_ops.dart';
part 'auth_credential_ops.dart';

class AuthService extends ChangeNotifier {
  static const int maxAccounts = AccountRegistry.maxAccounts;

  static AuthService? _instance;
  static AuthService? get instance => _instance;
  static VoidCallback? _disconnectRealtime;
  static void registerRealtimeDisconnect(VoidCallback callback) {
    _disconnectRealtime = callback;
  }

  static DateTime? _lastUnauthorizedAt;
  static Future<void>? _unauthorizedRecovery;

  final AccountRegistry _accounts = AccountRegistry();

  String? pendingChallenge;
  String? pendingUserId;
  Map<String, dynamic>? pendingLoginUser;
  bool get requiresSecondFactor => pendingChallenge != null;
  void cancelPendingLogin() {
    pendingChallenge = null;
    pendingUserId = null;
    pendingLoginUser = null;
  }

  Map<String, dynamic>? _session;
  Map<String, dynamic>? _profile;

  Map<String, dynamic>? get user => _profile;
  bool get isAuthenticated => _session != null && currentUserId != null;
  String? get token => _session?['access_token']?.toString();
  String? get currentUserId => _profile?['id']?.toString();
  bool get isDev =>
      _profile?['is_dev'] == true ||
      ['dev', 'developer']
          .contains(_profile?['role']?.toString().trim().toLowerCase());
  bool get isCeo =>
      _profile?['is_ceo'] == true ||
      ['owner', 'ceo', 'co-ceo', 'co_ceo', 'founder', 'fundador']
          .contains(_profile?['role']?.toString().trim().toLowerCase());
  bool get isAdmin =>
      _profile?['is_admin'] == true ||
      ['admin', 'administrator', 'co_admin']
          .contains(_profile?['role']?.toString().trim().toLowerCase());
  bool get isMod =>
      _profile?['is_mod'] == true ||
      ['mod', 'moderator']
          .contains(_profile?['role']?.toString().trim().toLowerCase());
  bool get isBetaTester =>
      _profile?['is_betatester'] == true || _profile?['role'] == 'betatester';
  bool get isStaff => canBypassMaintenanceMap(_profile);
  bool get canBypassMaintenance => canBypassMaintenanceMap(_profile);

  static bool _truthyFlag(dynamic value) {
    if (value == true || value == 1) return true;
    if (value is String) {
      final s = value.trim().toLowerCase();
      return s == 'true' || s == '1' || s == 't' || s == 'yes';
    }
    return false;
  }

  static const Set<String> _maintenanceBypassRoles = {
    'founder',
    'fundador',
    'owner',
    'ceo',
    'co-ceo',
    'co_ceo',
    'admin',
    'administrator',
    'co_admin',
    'developer',
    'dev',
    'mod',
    'moderator',
    'staff',
  };

  static bool canBypassMaintenanceMap(Map<String, dynamic>? profile) {
    if (profile == null) return false;
    if (_truthyFlag(profile['is_staff']) ||
        _truthyFlag(profile['is_admin']) ||
        _truthyFlag(profile['is_ceo']) ||
        _truthyFlag(profile['is_founder']) ||
        _truthyFlag(profile['is_dev']) ||
        _truthyFlag(profile['is_mod'])) {
      return true;
    }
    final role = profile['role']?.toString().trim().toLowerCase() ?? '';
    final staffRole =
        profile['staff_role']?.toString().trim().toLowerCase() ?? '';
    return _maintenanceBypassRoles.contains(role) ||
        _maintenanceBypassRoles.contains(staffRole);
  }

  List<SavedAccount> get savedAccounts => _accounts.all;
  bool get canAddAccount => _accounts.canAddMore;

  void notifyAuthChanged() => notifyListeners();
  Future<void> acceptSecuritySession(Map<String, dynamic> session) async {
    if (_profile == null) return;
    await _applySession(session, _profile!);
    await _syncCurrentAccount();
    notifyListeners();
  }

  static Future<String?> getToken() async {
    final memory = _instance?.token;
    if (memory != null && memory.isNotEmpty) return memory;
    final secure = await SecureStorageService.getAccessToken();
    if (secure != null && secure.isNotEmpty) return secure;
    final session = await AuthSessionStore.readSession();
    final fromPrefs = session?['access_token']?.toString();
    if (fromPrefs != null && fromPrefs.isNotEmpty) return fromPrefs;
    return null;
  }

  static Future<String?> getCurrentUserId() async {
    final memory = _instance?.currentUserId;
    if (memory != null && memory.isNotEmpty) return memory;
    final user = await AuthSessionStore.readUser();
    final id = user?['id']?.toString();
    if (id != null && id.isNotEmpty) return id;
    return null;
  }

  static Future<AuthService> init() async {
    final instance = AuthService();
    _instance = instance;
    await instance._accounts.load();
    await instance._restore();

    if (instance._session != null) {
      await SecureStorageService.migrateFromSharedPreferences();
      await instance._loadProfile();
      await instance._syncCurrentAccount();
    }
    return instance;
  }

  Future<void> _restore() async {
    _session = await AuthSessionStore.readSession();
    _profile = await AuthSessionStore.readUser();

    final secureAccess = await SecureStorageService.getAccessToken();
    final secureRefresh = await SecureStorageService.getRefreshToken();

    if (_session == null) {
      if (secureAccess != null && secureAccess.isNotEmpty) {
        _session = {'access_token': secureAccess};
        if (secureRefresh != null && secureRefresh.isNotEmpty) {
          _session!['refresh_token'] = secureRefresh;
        }
      }
    } else {
      if ((_session!['access_token']?.toString() ?? '').isEmpty &&
          secureAccess != null &&
          secureAccess.isNotEmpty) {
        _session!['access_token'] = secureAccess;
      }
      if ((_session!['refresh_token']?.toString() ?? '').isEmpty &&
          secureRefresh != null &&
          secureRefresh.isNotEmpty) {
        _session!['refresh_token'] = secureRefresh;
      }
    }

    if (_session != null &&
        (_session!['access_token']?.toString() ?? '').isEmpty) {
      _session = null;
    }

    await _reconcileEmail();
  }

  Future<void> _reconcileEmail() async {
    final uid = _profile?['id']?.toString();
    if (uid == null || _profile == null) return;
    final current = _profile!['email']?.toString() ?? '';
    if (isRealEmail(current)) return;
    final stored = await AuthSessionStore.readLinkedEmail(uid);
    if (stored != null && isRealEmail(stored)) {
      _profile!['email'] = stored;
      await AuthSessionStore.writeUser(_profile!);
    }
  }

  Future<void> _loadProfile() async {
    final uid = currentUserId;
    final tkn = token;
    if (uid == null || tkn == null) return;
    final data = await AuthApi.fetchProfile(uid, tkn);
    if (data == null || _profile == null) return;
    final stored = await AuthSessionStore.readLinkedEmail(uid);
    final resolved = resolveEmail(
      incoming: data['email']?.toString(),
      current: _profile!['email']?.toString(),
      stored: stored,
    );
    data['email'] = resolved;
    await PushNotificationService.syncNotificationPreferences(data);
    if (isRealEmail(resolved)) {
      await AuthSessionStore.writeLinkedEmail(uid, resolved);
    }
    _profile = data;
    await AuthSessionStore.writeUser(data);
  }

  void updateEquippedBadge(String? badgeId) {
    final profile = _profile;
    if (profile == null) return;
    profile['equipped_badge_id'] = badgeId;
    unawaited(AuthSessionStore.writeUser(profile));
    notifyListeners();
  }

  Future<void> logout() async {
    final currentId = currentUserId;
    _disconnectRealtime?.call();
    await PushNotificationService.onUserLoggedOut();
    try {
      await AuthApi.logoutRemote().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await _clearSession();
    if (currentId != null) {
      await _accounts.remove(currentId);
    }
    notifyListeners();
  }

  Future<void> logoutCurrentOnly() async {
    _disconnectRealtime?.call();
    await PushNotificationService.onUserLoggedOut();
    try {
      await AuthApi.logoutRemote().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await _clearSession();
    notifyListeners();
  }

  Future<void> _clearSession() async {
    _disconnectRealtime?.call();
    cancelPendingLogin();
    _session = null;
    _profile = null;
    await AuthSessionStore.clearAll();
  }

  Future<bool> checkLoggedIn() async {
    final uid = currentUserId;
    if (_session == null || uid == null) return false;

    final outcome = await _verifySession();
    if (outcome == SessionOutcome.rejected) {
      await _clearSession();
      notifyListeners();
      return false;
    }

    await _loadProfile();
    await _syncCurrentAccount();
    return true;
  }

  Future<SessionOutcome> _verifySession() async {
    var tkn = token;
    if (tkn == null || tkn.isEmpty) {
      final outcome = await TokenRefresher.refresh();
      if (outcome == SessionOutcome.authenticated) {
        _session = await AuthSessionStore.readSession();
      }
      return outcome;
    }

    final uid = currentUserId;
    if (uid == null || uid.isEmpty) return SessionOutcome.offline;
    final status = await AuthApi.profileStatus(uid, tkn);
    if (status == 401) {
      final outcome = await TokenRefresher.refresh();
      if (outcome == SessionOutcome.authenticated) {
        _session = await AuthSessionStore.readSession();
      }
      return outcome;
    }
    if (status == 200) return SessionOutcome.authenticated;
    return SessionOutcome.offline;
  }

  Future<void> updateLocalEmail(String newEmail) async {
    final clean = newEmail.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@')) return;
    final uid = currentUserId;
    if (_profile != null) {
      _profile!['email'] = clean;
    } else {
      _profile = {'email': clean};
    }
    if (uid != null) {
      await AuthSessionStore.writeDismissedEmail(uid, clean);
    }
    await AuthSessionStore.writeUser(_profile!);
    await _syncCurrentAccount();
    notifyListeners();
  }

  static Future<void> handleUnauthorized() {
    final inst = _instance;
    if (inst == null || inst._session == null) return Future.value();
    if (_unauthorizedRecovery != null) return _unauthorizedRecovery!;
    final now = DateTime.now();
    if (_lastUnauthorizedAt != null &&
        now.difference(_lastUnauthorizedAt!) < const Duration(seconds: 10)) {
      return Future.value();
    }
    _lastUnauthorizedAt = now;
    return _unauthorizedRecovery =
        inst._recoverFromUnauthorized().whenComplete(() {
      _unauthorizedRecovery = null;
    });
  }

  Future<void> _recoverFromUnauthorized() async {
    final outcome = await TokenRefresher.refresh();
    if (outcome == SessionOutcome.authenticated) {
      _lastUnauthorizedAt = null;
      _session = await AuthSessionStore.readSession();
      notifyListeners();
      return;
    }
    if (outcome == SessionOutcome.offline) return;
    await _forceLogout();
  }

  Future<void> _forceLogout() async {
    await _clearSession();
    notifyListeners();
    final nav = PushNotificationService.navigatorKey.currentState;
    if (nav == null) return;
    nav.pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
      (route) => false,
    );
  }

  Future<void> refreshProfile() async {
    await _loadProfile();
    await _syncCurrentAccount();
    notifyListeners();
  }

  Future<void> ensureSessionFresh() async {
    if (_session == null) return;
    final outcome = await _verifySession();
    if (outcome == SessionOutcome.rejected) {
      await _forceLogout();
      return;
    }
    if (outcome == SessionOutcome.authenticated) {
      await _syncCurrentAccount();
      notifyListeners();
    }
  }
}
