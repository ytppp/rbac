import '../core/api_client.dart';
import '../models/comment.dart';

/// 评论：列表公开，发布 / 删除 / 点赞需要登录
class CommentsApi {
  CommentsApi(this._api);

  final ApiClient _api;

  Future<CommentsResult> list(
    int noteId, {
    int page = 1,
    int perPage = 20,
    String? sort,
  }) async {
    final data = await _api.get('/notes/$noteId/comments', query: {
      'page': page,
      'per_page': perPage,
      if (sort != null) 'sort': sort,
    }, auth: true);

    return CommentsResult.fromJson(_asMap(data));
  }

  Future<Comment> create(
    int noteId, {
    required String content,
    int? parentId,
  }) async {
    final data = await _api.post('/notes/$noteId/comments', body: {
      'content': content,
      if (parentId != null) 'parent_id': parentId,
    });

    return Comment.fromJson(_asMap(data));
  }

  Future<int> setLiked(int commentId, {required bool liked}) async {
    final data = liked
        ? await _api.post('/comments/$commentId/like')
        : await _api.delete('/comments/$commentId/unlike');

    return (_asMap(data)['likes'] as num?)?.toInt() ?? 0;
  }

  Future<void> delete(int commentId) async {
    await _api.delete('/comments/$commentId');
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}
