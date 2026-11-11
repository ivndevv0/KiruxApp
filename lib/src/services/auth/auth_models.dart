class AuthSessionPayload {
  final Map<String, dynamic> session;
  final Map<String, dynamic>? user;

  const AuthSessionPayload({required this.session, this.user});
}

class RegisterResult {
  final String? error;
  final Map<String, dynamic>? session;
  final Map<String, dynamic>? user;

  const RegisterResult({this.error, this.session, this.user});
}

class SavedAccount {
  final String userId;
  final String email;
  final String username;
  final String fullName;
  final String avatarUrl;
  final String? refreshToken;
  final DateTime lastActive;

  SavedAccount({
    required this.userId,
    required this.email,
    required this.username,
    required this.fullName,
    required this.avatarUrl,
    this.refreshToken,
    required this.lastActive,
  });

  factory SavedAccount.fromJson(Map<String, dynamic> map) => SavedAccount(
        userId: map['userId']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        username: map['username']?.toString() ?? '',
        fullName: map['fullName']?.toString() ?? '',
        avatarUrl: map['avatarUrl']?.toString() ?? '',
        refreshToken: map['refreshToken']?.toString(),
        lastActive: map['lastActive'] != null
            ? DateTime.tryParse(map['lastActive'].toString()) ?? DateTime.now()
            : DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'email': email,
        'username': username,
        'fullName': fullName,
        'avatarUrl': avatarUrl,
        'refreshToken': refreshToken,
        'lastActive': lastActive.toIso8601String(),
      };
}

bool isRealEmail(String value) =>
    value.contains('@') &&
    !value.endsWith('@kirux.eu') &&
    !value.endsWith('@localhost');

String resolveEmail({
  required String? incoming,
  required String? current,
  required String? stored,
}) {
  if (incoming != null && isRealEmail(incoming)) return incoming;
  if (current != null && isRealEmail(current)) return current;
  if (stored != null && isRealEmail(stored)) return stored;
  return incoming ?? current ?? stored ?? '';
}

class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

class NeedsPasswordSetupException implements Exception {
  final String userId;
  final String email;
  final String username;

  const NeedsPasswordSetupException({
    required this.userId,
    required this.email,
    required this.username,
  });

  @override
  String toString() =>
      'NeedsPasswordSetupException(userId: $userId, email: $email)';
}

enum SessionOutcome {
  authenticated,
  offline,
  rejected,
}
