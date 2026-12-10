import '../core/api_client.dart';
import '../models/auth_user.dart';

/// 认证相关接口。社区端登录带的是同一套 JWT，不需要额外的 client 标识，
/// 因此不会触发后台的两步验证挑战（那是 `client=admin` 才有的分支）。
class AuthApi {
  AuthApi(this._api);

  final ApiClient _api;

  Future<AuthResult> login({required String email, required String password}) async {
    final data = await _api.post(
      '/auth/login',
      auth: false,
      body: {'email': email.trim(), 'password': password},
    );

    return AuthResult.fromJson(_asMap(data));
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final data = await _api.post(
      '/auth/register',
      auth: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );

    return AuthResult.fromJson(_asMap(data));
  }

  Future<AuthResult> me() async {
    final data = await _api.get('/auth/me');
    return AuthResult.fromJson(_asMap(data));
  }

  Future<void> logout() async {
    try {
      await _api.delete('/auth/logout');
    } catch (_) {
      // token 已过期也允许退出：本地清理后即可
    }
  }

  /// 忘记密码：后端发重置邮件（SMTP 未配置时只写容器内 tmp/mails）
  Future<void> forgotPassword(String email) async {
    await _api.post(
      '/auth/password/forgot',
      auth: false,
      body: {'email': email.trim()},
    );
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}
