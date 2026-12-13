class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    this.avatarKey,
  });

  final String id;
  final String email;
  final String displayName;

  /// Khóa riêng trong kho ảnh. Có giá trị thì hồ sơ đã có ảnh đại diện.
  final String? avatarKey;

  bool get hasAvatar => avatarKey != null && avatarKey!.isNotEmpty;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String? ?? '',
    avatarKey: json['avatarKey'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'avatarKey': avatarKey,
  };
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final UserProfile user;

  AuthSession withUser(UserProfile updated) =>
      AuthSession(token: token, user: updated);
}
