import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/note.dart';

/// 个人中心：我发布的（含已下架）/ 我的收藏 / 我点赞的
class MeApi {
  MeApi(this._api);

  final ApiClient _api;

  Future<FeedPage> myNotes({int page = 1, int perPage = ApiConfig.pageSize}) {
    return _feed('/me/notes', page: page, perPage: perPage);
  }

  Future<FeedPage> favorites({int page = 1, int perPage = ApiConfig.pageSize}) {
    return _feed('/me/favorites', page: page, perPage: perPage);
  }

  Future<FeedPage> likes({int page = 1, int perPage = ApiConfig.pageSize}) {
    return _feed('/me/likes', page: page, perPage: perPage);
  }

  Future<FeedPage> _feed(
    String path, {
    required int page,
    required int perPage,
  }) async {
    final data = await _api.get(path, query: {'page': page, 'per_page': perPage});
    final map = data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};

    // /me/* 不带 channels，用 FeedPage 承载列表与分页即可
    return FeedPage.fromJson(map);
  }
}
