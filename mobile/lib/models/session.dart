/// 登录设备（个人中心 → 账号安全）
class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.ip,
    required this.userAgent,
    this.lastSeenAt,
    this.createdAt,
    this.current = false,
  });

  final int id;
  final String ip;
  final String userAgent;
  final String? lastSeenAt;
  final String? createdAt;
  final bool current;

  /// 从 UA 里猜一个设备名，展示比原始 UA 友好
  String get deviceLabel {
    final ua = userAgent.toLowerCase();
    if (ua.contains('iphone')) return 'iPhone';
    if (ua.contains('ipad')) return 'iPad';
    if (ua.contains('android')) return 'Android 手机';
    if (ua.contains('macintosh') || ua.contains('mac os')) return 'Mac';
    if (ua.contains('windows')) return 'Windows 电脑';
    if (ua.contains('linux')) return 'Linux 设备';
    return '未知设备';
  }

  factory DeviceSession.fromJson(Map<String, dynamic> json) {
    return DeviceSession(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ip: json['ip']?.toString() ?? '',
      userAgent: json['user_agent']?.toString() ?? '',
      lastSeenAt: json['last_seen_at']?.toString(),
      createdAt: json['created_at']?.toString(),
      current: json['current'] == true,
    );
  }
}

/// 安全活动流水（登录 / 改密 / 强认证变更）
class SecurityEvent {
  const SecurityEvent({
    required this.id,
    required this.action,
    required this.label,
    this.detail,
    this.ip,
    this.createdAt,
  });

  final int id;
  final String action;
  final String label;
  final String? detail;
  final String? ip;
  final String? createdAt;

  factory SecurityEvent.fromJson(Map<String, dynamic> json) {
    return SecurityEvent(
      id: (json['id'] as num?)?.toInt() ?? 0,
      action: json['action']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      detail: json['detail']?.toString(),
      ip: json['ip']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

/// 作者主页信息
class AuthorProfile {
  const AuthorProfile({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.notesCount = 0,
  });

  final int id;
  final String name;
  final String? avatarUrl;
  final int notesCount;

  factory AuthorProfile.fromJson(Map<String, dynamic> json) {
    final avatar = json['avatar_url']?.toString();

    return AuthorProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      avatarUrl: (avatar == null || avatar.isEmpty) ? null : avatar,
      notesCount: (json['notes_count'] as num?)?.toInt() ?? 0,
    );
  }
}
