import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/token_store.dart';
import '../data/auth_api.dart';
import '../data/profile_api.dart';
import '../models/auth_user.dart';

/// 全局登录态：token 的读写、用户信息缓存、登录 / 注册 / 退出。
///
/// 用 ChangeNotifier 而不是引入状态管理库：页面只需
/// `ListenableBuilder(listenable: auth, builder: ...)` 局部刷新，
/// 依赖少、行为可预期。
class AuthController extends ChangeNotifier {
  AuthController({
    required this.api,
    required this.tokens,
    required AuthApi authApi,
    required ProfileApi profileApi,
  })  : _authApi = authApi,
        _profileApi = profileApi {
    // 续期彻底失败（被下线 / 改密吊销 / refresh 过期）时由 ApiClient 回调
    api.onSessionExpired = handleSessionExpired;
  }

  final ApiClient api;
  final TokenStore tokens;
  final AuthApi _authApi;
  final ProfileApi _profileApi;

  AuthUser? _user;
  bool _busy = false;
  bool _ready = false;
  String? _error;

  AuthUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get busy => _busy;
  bool get ready => _ready;
  String? get error => _error;

  /// 启动时恢复登录态：先用本地缓存的用户信息占位，再静默校验 token。
  Future<void> bootstrap() async {
    if (!tokens.hasSession) {
      _ready = true;
      notifyListeners();
      return;
    }

    _user = AuthUser.tryParse(tokens.cachedUser);
    notifyListeners();

    try {
      final result = await _authApi.me();
      _user = result.user;
      await tokens.saveUser(result.user.toJsonString());
    } on ApiException {
      // access 过期会自动续期；续期也失败说明登录确实失效
      await _clearSession();
    }

    _ready = true;
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _setBusy(true);

    try {
      final result = await _authApi.login(email: email, password: password);
      await _apply(result);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    _setBusy(true);

    try {
      final result = await _authApi.register(
        name: name,
        email: email,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      await _apply(result);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    await _authApi.logout();
    await _clearSession();
    notifyListeners();
  }

  /// 拉到最新的本人资料（改昵称 / 换邮箱后调用）
  Future<void> refreshProfile() async {
    if (!isLoggedIn) return;

    try {
      final result = await _profileApi.profile();
      _user = result.user;
      await tokens.saveUser(result.user.toJsonString());
      notifyListeners();
    } on ApiException {
      // 静默失败：下次打开「我的」再补
    }
  }

  /// 资料页里直接更新缓存，避免多发一次 /profile
  Future<void> applyUser(AuthUser user) async {
    _user = user;
    await tokens.saveUser(user.toJsonString());
    notifyListeners();
  }

  /// 会话彻底失效：清理本地并提醒界面回到未登录态
  void handleSessionExpired() {
    _clearSession();
    _error = '登录状态已失效，请重新登录';
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<void> _apply(AuthResult result) async {
    if (result.accessToken.isEmpty || result.refreshToken.isEmpty) {
      throw ApiException('登录响应缺少凭证，请检查后端版本');
    }

    await tokens.save(
      access: result.accessToken,
      refresh: result.refreshToken,
    );
    await tokens.saveUser(result.user.toJsonString());

    _user = result.user;
    _error = null;
  }

  Future<void> _clearSession() async {
    await tokens.clear();
    _user = null;
  }

  void _setBusy(bool value) {
    _busy = value;
    if (value) _error = null;
    notifyListeners();
  }
}
