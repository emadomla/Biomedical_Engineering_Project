class UserProfile {
  const UserProfile({
    required this.username,
    this.age,
    required this.lastLoginAt,
  });

  final String username;
  final int? age;
  final DateTime lastLoginAt;

  String get initials {
    final trimmed = username.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'username': username,
        'age': age,
        'lastLoginAt': lastLoginAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      username: json['username'] as String? ?? 'User',
      age: json['age'] as int?,
      lastLoginAt: DateTime.tryParse(json['lastLoginAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
