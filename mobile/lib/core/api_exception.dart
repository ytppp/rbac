import 'package:dio/dio.dart';

import 'api_config.dart';

/// 统一的接口异常：把后端的 `{ error, details }` 转成一句可直接展示的中文提示。
///
/// 后端约定（见 README「响应约定」）：
///   - 401 未登录 / token 失效
///   - 403 已登录但缺权限
///   - 422 参数校验失败，details 为字段级错误
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final dynamic details;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;

    if (response != null) {
      final data = response.data;
      var message = '请求失败（${response.statusCode}）';

      if (data is Map) {
        final raw = data['error'] ?? data['message'];
        if (raw is String && raw.isNotEmpty) message = raw;

        // 字段级校验错误：拼上第一条具体原因，比只显示「数据校验失败」有用
        final details = data['details'];
        if (details is Map && details.isNotEmpty) {
          final first = details.values.first;
          final text = first is List && first.isNotEmpty
              ? first.first.toString()
              : first.toString();
          if (text.isNotEmpty) message = '$message：$text';
        }
      }

      return ApiException(message, statusCode: response.statusCode, details: data);
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return ApiException('网络超时，请检查网络后重试');
    }

    return ApiException('无法连接服务器：${ApiConfig.baseUrl}');
  }

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}
