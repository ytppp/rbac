import '../core/api_client.dart';
import '../core/api_config.dart';
import '../models/note.dart';

/// 发布与「我的内容」管理。
///
/// 移动端不包含后台管理台，但发布链路必须完整，所以直接复用后端的内容写接口：
///   1. POST /admin/note_images        （multipart）→ 封面 url
///   2. POST /admin/notes              → 草稿（后端强制 status=draft）
///   3. PATCH /admin/notes/:id         → 继续编辑
///   4. POST /admin/notes/:id/submit   → 提交审核
///   5. POST /admin/notes/:id/withdraw → 撤回待审
///   6. GET  /admin/notes              → 我的全部内容（含草稿 / 待审 / 驳回）
///
/// 这些接口按 RBAC 校验，「注册用户」角色默认已有
/// content:note:create / update / submit / withdraw / list 权限；
/// 审核动作（approve / reject）不在这里，留在运营后台。
class PublishApi {
  PublishApi(this._api);

  final ApiClient _api;

  /// 上传封面，返回可直接写进内容的图片地址
  Future<String> uploadCover(String filePath) async {
    await _api.refreshIfNeeded();
    final data = await _api.uploadFile('/admin/note_images', filePath: filePath);
    final url = (data is Map) ? data['url']?.toString() : null;

    if (url == null || url.isEmpty) {
      throw Exception('封面上传失败，请重试');
    }
    return url;
  }

  /// 我的内容（含草稿）。status 为空则返回全部状态。
  Future<FeedPage> myNotes({
    String? status,
    String? keyword,
    int page = 1,
    int perPage = ApiConfig.pageSize,
  }) async {
    final data = await _api.get('/admin/notes', query: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (keyword != null && keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      'page': page,
      'per_page': perPage,
    });

    return FeedPage.fromJson(
      data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{},
    );
  }

  Future<Note> createDraft({
    required String title,
    required String channel,
    required String content,
    required String coverUrl,
    double coverRatio = 0.75,
    List<String> tags = const [],
  }) async {
    final data = await _api.post('/admin/notes', body: {
      'title': title.trim(),
      'channel': channel,
      'content': content,
      'cover_url': coverUrl,
      'cover_ratio': coverRatio,
      if (tags.isNotEmpty) 'tags': tags,
    });

    return Note.fromJson(_asMap(data));
  }

  Future<Note> update({
    required int id,
    required String title,
    required String channel,
    required String content,
    required String coverUrl,
    double coverRatio = 0.75,
    List<String> tags = const [],
  }) async {
    final data = await _api.patch('/admin/notes/$id', body: {
      'title': title.trim(),
      'channel': channel,
      'content': content,
      'cover_url': coverUrl,
      'cover_ratio': coverRatio,
      if (tags.isNotEmpty) 'tags': tags,
    });

    return Note.fromJson(_asMap(data));
  }

  /// 提交审核：草稿 / 驳回 → 待审
  Future<void> submit(int noteId) async {
    await _api.post('/admin/notes/$noteId/submit');
  }

  /// 撤回待审：待审 → 草稿
  Future<void> withdraw(int noteId) async {
    await _api.post('/admin/notes/$noteId/withdraw');
  }

  Future<void> deleteDraft(int noteId) async {
    await _api.delete('/admin/notes/$noteId');
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}
