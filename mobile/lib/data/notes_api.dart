import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/note.dart';

/// 内容公开接口（首页 / 频道 / 标签 / 搜索 / 详情 / 点赞 / 收藏 / 举报）
class NotesApi {
  NotesApi(this._api);

  final ApiClient _api;

  /// 列表。`channel` 传「推荐」等价于不过滤（后端识别虚拟频道）；
  /// `sort=hot` 用于热门排序（频道页 / 发现页）。
  Future<FeedPage> feed({
    String? channel,
    String? tag,
    String? keyword,
    String? sort,
    int page = 1,
    int perPage = ApiConfig.pageSize,
  }) async {
    final data = await _api.get('/notes', query: {
      if (channel != null && channel.isNotEmpty) 'channel': channel,
      if (tag != null && tag.isNotEmpty) 'tag': tag,
      if (keyword != null && keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (sort != null && sort.isNotEmpty) 'sort': sort,
      'page': page,
      'per_page': perPage,
    });

    return FeedPage.fromJson(_asMap(data));
  }

  Future<Note> detail(int id) async {
    final data = await _api.get('/notes/$id');
    return Note.fromJson(_asMap(data));
  }

  /// 点赞 / 取消点赞，返回后端最新的点赞数
  Future<int> setLiked(int id, {required bool liked}) async {
    final data = liked
        ? await _api.post('/notes/$id/like')
        : await _api.delete('/notes/$id/unlike');

    return (_asMap(data)['likes'] as num?)?.toInt() ?? 0;
  }

  Future<bool> setFavorited(int id, {required bool favorited}) async {
    final data = favorited
        ? await _api.post('/notes/$id/favorite')
        : await _api.delete('/notes/$id/unfavorite');

    return _asMap(data)['favorited'] == true;
  }

  Future<List<ChannelInfo>> channels() async {
    final data = await _api.get('/channels', auth: false);
    final items = (_asMap(data)['items'] as List?) ?? const [];

    return items
        .whereType<Map>()
        .map((item) => ChannelInfo.fromJson(item.cast<String, dynamic>()))
        .toList();
  }

  /// 举报内容（不能举报自己的，后端会拦）
  Future<void> report(int noteId, {required String reason, String? detail}) async {
    await _api.post('/notes/$noteId/reports', body: {
      'reason': reason,
      if (detail != null && detail.isNotEmpty) 'detail': detail,
    });
  }

  Future<void> reportComment(int commentId, {required String reason}) async {
    await _api.post('/comments/$commentId/reports', body: {'reason': reason});
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}
