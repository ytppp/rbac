import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/auth_user.dart';
import '../models/note.dart';
import '../models/paged.dart';
import '../models/session.dart';

/// 个人资料、账号安全（登录设备 / 安全活动）、作者主页
class ProfileApi {
  ProfileApi(this._api);

  final ApiClient _api;

  Future<AuthResult> profile() async {
    final data = await _api.get('/profile');
    return AuthResult.fromJson(_asMap(data));
  }

  Future<AuthUser> updateProfile({required String name, required String email}) async {
    final data = await _api.patch('/profile', body: {'name': name, 'email': email});
    return AuthUser.fromJson(_asMap(data));
  }

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _api.patch('/profile/password', body: {
      'current_password': currentPassword,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
  }

  Future<List<DeviceSession>> sessions() async {
    final data = await _api.get('/profile/sessions');
    final items = (_asMap(data)['items'] as List?) ?? const [];

    return items
        .whereType<Map>()
        .map((item) => DeviceSession.fromJson(item.cast<String, dynamic>()))
        .toList();
  }

  Future<void> revokeSession(int id) async {
    await _api.delete('/profile/sessions/$id');
  }

  /// 下线除当前设备外的全部会话，返回被下线的数量
  Future<int> revokeOthers() async {
    final data = await _api.delete('/profile/sessions');
    return (_asMap(data)['count'] as num?)?.toInt() ?? 0;
  }

  Future<Paged<SecurityEvent>> securityEvents({
    int page = 1,
    int perPage = ApiConfig.pageSize,
  }) async {
    final data = await _api.get('/profile/security_events', query: {
      'page': page,
      'per_page': perPage,
    });

    return Paged<SecurityEvent>.fromJson(
      _asMap(data),
      SecurityEvent.fromJson,
    );
  }

  /// 作者主页：作者信息 + 已发布内容
  Future<AuthorDetail> author(int id, {int page = 1}) async {
    final data = await _api.get('/authors/$id', query: {
      'page': page,
      'per_page': ApiConfig.pageSize,
    }, auth: true);
    final map = _asMap(data);

    return AuthorDetail(
      author: AuthorProfile.fromJson(
        (map['author'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      page: Paged<Note>.fromJson(map, Note.fromJson),
    );
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}

class AuthorDetail {
  const AuthorDetail({required this.author, required this.page});

  final AuthorProfile author;
  final Paged<Note> page;
}
