import 'dart:convert';

/// 当前登录用户（`UserSerializer` 的字段子集）
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.avatarUrl,
    this.muted = false,
    this.otpEnabled = false,
  });

  final int id;
  final String email;
  final String name;
  final String? avatarUrl;

  /// 被禁言时仍能浏览，只是不能评论
  final bool muted;
  final bool otpEnabled;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final rawAvatar = json['avatar_url']?.toString();

    return AuthUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      email: json['email']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      avatarUrl: (rawAvatar == null || rawAvatar.isEmpty) ? null : rawAvatar,
      muted: json['muted'] == true,
      otpEnabled: json['otp_enabled'] == true,
    );
  }

  String toJsonString() => jsonEncode({
        'id': id,
        'email': email,
        'name': name,
        'avatar_url': avatarUrl,
        'muted': muted,
        'otp_enabled': otpEnabled,
      });

  static AuthUser? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final data = jsonDecode(raw);
      if (data is Map) return AuthUser.fromJson(data.cast<String, dynamic>());
    } catch (_) {
      // 缓存损坏就当没有，等 /auth/me 补回来
    }
    return null;
  }
}

/// 登录 / 注册 / 续期 / me 的统一响应
class AuthResult {
  const AuthResult({
    required this.user,
    this.accessToken = '',
    this.refreshToken = '',
    this.roles = const [],
    this.permissions = const [],
    this.otpSetupRequired = false,
  });

  final AuthUser user;
  final String accessToken;
  final String refreshToken;
  final List<String> roles;
  final List<String> permissions;

  /// 高权限账号未完成强认证（后台会 403）；社区端登录一般不会触发
  final bool otpSetupRequired;

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      user: AuthUser.fromJson(
        (json['user'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      accessToken: json['access_token']?.toString() ?? '',
      refreshToken: json['refresh_token']?.toString() ?? '',
      roles: (json['roles'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      permissions:
          (json['permissions'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      otpSetupRequired: json['otp_setup_required'] == true,
    );
  }

  bool get canPublish =>
      permissions.contains('content:note:create') ||
      permissions.any((code) => code.startsWith('system:')) ||
      roles.contains('super_admin');
}
