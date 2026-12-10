import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'token_store.dart';

/// 统一的 HTTP 客户端。
///
/// 职责：
///   1. 自动带上 `Authorization: Bearer <access token>`；
///   2. 遇到 401 时用 refresh token 续期一次并重放原请求；
///   3. 把 Dio 的异常统一成 [ApiException]，页面只处理一种错误类型；
///   4. 续期失败（被下线 / refresh 过期 / 改密吊销）时回调 [onSessionExpired]，
///      由上层清理登录态并提示重新登录。
class ApiClient {
  ApiClient(this.tokens)
      : _dio = Dio(
          BaseOptions(
            baseUrl: _normalizeBase(ApiConfig.baseUrl),
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {'Accept': 'application/json'},
            // 后端把 4xx 的 body 也写成 JSON，这里不让 Dio 直接抛，
            // 由我们自己读 body 生成可读文案
            validateStatus: (status) => status != null && status < 500,
          ),
        );

  final TokenStore tokens;
  final Dio _dio;

  /// baseUrl 统一补尾斜杠、path 统一去掉前导斜杠。
  /// 这样无论 Dio 内部是按字符串拼接还是按 URI resolve，都不会吃掉 `/api/v1`。
  static String _normalizeBase(String base) {
    final trimmed = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    return '$trimmed/';
  }

  static String _normalizePath(String path) {
    if (path.startsWith('/')) return path.substring(1);
    return path;
  }

  /// 登录态彻底失效时触发（由 AuthController 注册）
  void Function()? onSessionExpired;

  /// 并发请求同时 401 时，共享同一次续期，避免打多次 /auth/refresh
  /// （后端 refresh 是轮换制，重复使用旧票据会被判定为泄露并直接下线）
  Future<bool>? _refreshing;

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
  }) {
    return _send('GET', path, query: query, auth: auth);
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) {
    return _send('POST', path, body: body, query: query, auth: auth);
  }

  Future<dynamic> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) {
    return _send('PATCH', path, body: body, query: query, auth: auth);
  }

  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
  }) {
    return _send('DELETE', path, body: body, query: query, auth: auth);
  }

  /// 上传文件（发布封面）。走 multipart，不走续期重试：
  /// 万一 token 过期，先用 [refreshIfNeeded] 续期再重新上传。
  Future<dynamic> uploadFile(
    String path, {
    required String filePath,
    String field = 'file',
    bool retried = false,
  }) async {
    final form = FormData.fromMap({
      field: await MultipartFile.fromFile(filePath),
    });

    try {
      final response = await _dio.post<dynamic>(
        _normalizePath(path),
        data: form,
        options: Options(headers: _authHeaders()),
      );

      return _unwrap(response);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    } on _UnauthorizedException {
      // 上传体是一次性流，不能直接重放：先续期，再重新读文件上传
      if (!retried && await _refreshToken()) {
        return uploadFile(path, filePath: filePath, field: field, retried: true);
      }

      onSessionExpired?.call();
      throw ApiException('登录状态已失效，请重新登录', statusCode: 401);
    }
  }

  /// 主动续期（上传前调用；正常请求由 [_send] 内部自动处理）
  Future<bool> refreshIfNeeded() {
    final token = tokens.accessToken;
    if (token == null || token.isEmpty) return Future.value(false);
    return _refreshToken();
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool auth = true,
    bool retried = false,
  }) async {
    try {
      final response = await _dio.request<dynamic>(
        _normalizePath(path),
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: auth ? _authHeaders() : null,
        ),
      );

      return _unwrap(response);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    } on _UnauthorizedException {
      if (!retried && auth) {
        final refreshed = await _refreshToken();
        if (refreshed) {
          return _send(
            method,
            path,
            body: body,
            query: query,
            auth: auth,
            retried: true,
          );
        }

        onSessionExpired?.call();
      }

      throw ApiException('登录状态已失效，请重新登录', statusCode: 401);
    }
  }

  Map<String, String> _authHeaders() {
    final token = tokens.accessToken;
    if (token == null || token.isEmpty) return const {};

    return {'Authorization': 'Bearer $token'};
  }

  /// 4xx 时把 body 转成异常抛出；2xx 直接返回 body
  dynamic _unwrap(Response<dynamic> response) {
    final status = response.statusCode ?? 0;

    if (status >= 200 && status < 300) return response.data;
    if (status == 401) throw const _UnauthorizedException();

    throw ApiException(
      _messageOf(response.data, status),
      statusCode: status,
      details: response.data is Map ? (response.data as Map)['details'] : null,
    );
  }

  String _messageOf(dynamic data, int status) {
    if (data is Map) {
      final raw = data['error'] ?? data['message'];
      if (raw is String && raw.isNotEmpty) return raw;
    }

    return '请求失败（$status）';
  }

  Future<bool> _refreshToken() {
    final pending = _refreshing;
    if (pending != null) return pending;

    final future = _doRefresh();
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refreshToken = tokens.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return false;

    try {
      final response = await _dio.post<dynamic>(
        'auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final status = response.statusCode ?? 0;
      final data = response.data;
      if (status < 200 || status >= 300 || data is! Map) {
        await tokens.clear();
        return false;
      }

      final access = data['access_token']?.toString() ?? '';
      final refresh = data['refresh_token']?.toString() ?? '';
      if (access.isEmpty || refresh.isEmpty) {
        await tokens.clear();
        return false;
      }

      // refresh token 轮换：必须保存后端新发的那一对
      await tokens.save(access: access, refresh: refresh);
      return true;
    } on DioException {
      await tokens.clear();
      return false;
    }
  }
}

/// 内部信号：401 需要走续期流程，不直接暴露给页面
class _UnauthorizedException implements Exception {
  const _UnauthorizedException();
}
