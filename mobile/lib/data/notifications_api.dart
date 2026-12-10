import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/app_notification.dart';

class NotificationsResult {
  const NotificationsResult({
    required this.items,
    required this.unread,
    required this.page,
    required this.totalPages,
  });

  final List<AppNotification> items;
  final int unread;
  final int page;
  final int totalPages;

  bool get hasMore => page < totalPages;

  const NotificationsResult.empty()
      : items = const [],
        unread = 0,
        page = 1,
        totalPages = 0;
}

/// 站内通知列表与已读
class NotificationsApi {
  NotificationsApi(this._api);

  final ApiClient _api;

  Future<NotificationsResult> list({
    int page = 1,
    int perPage = ApiConfig.pageSize,
  }) async {
    final data = await _api.get('/notifications', query: {
      'page': page,
      'per_page': perPage,
    });
    final map = data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};
    final meta = (map['meta'] as Map?)?.cast<String, dynamic>() ?? const {};

    return NotificationsResult(
      items: ((map['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((item) => AppNotification.fromJson(item.cast<String, dynamic>()))
          .toList(),
      unread: (map['unread'] as num?)?.toInt() ?? 0,
      page: (meta['page'] as num?)?.toInt() ?? 1,
      totalPages: (meta['total_pages'] as num?)?.toInt() ?? 1,
    );
  }

  /// 标记单条已读，返回剩余未读数
  Future<int> read(int id) async {
    final data = await _api.patch('/notifications/$id/read');
    return _unreadOf(data);
  }

  Future<int> readAll() async {
    final data = await _api.patch('/notifications/read_all');
    return _unreadOf(data);
  }

  int _unreadOf(dynamic data) {
    if (data is Map) return (data['unread'] as num?)?.toInt() ?? 0;
    return 0;
  }
}
