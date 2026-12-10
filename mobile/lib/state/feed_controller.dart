import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../data/notes_api.dart';
import '../models/note.dart';

/// 内容列表的通用状态机：刷新、翻页、切频道、点赞。
///
/// 首页 / 发现 / 频道页 / 作者页共用一套逻辑，页面只负责排版。
class FeedController extends ChangeNotifier {
  FeedController({
    required NotesApi api,
    this.channel,
    this.tag,
    this.keyword,
    this.sort,
    this.perPage = 20,
    this.loadChannels = true,
  }) : _api = api;

  final NotesApi _api;
  final int perPage;

  /// 首页 / 发现页需要频道栏；作者页不需要
  final bool loadChannels;

  String? channel;
  String? keyword;

  /// 标签聚合页用
  final String? tag;

  /// `hot` 走热门排序，空串走默认（置顶 / 推荐）顺序
  final String? sort;

  final List<Note> notes = [];
  final List<ChannelInfo> channels = [];

  int _page = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  bool _disposed = false;

  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;
  bool get isEmpty => notes.isEmpty && !_loading && _error == null;

  /// 首次加载 / 下拉刷新。重复调用时后一次会覆盖前一次的结果。
  Future<void> refresh() async {
    if (_loading) return;

    _loading = true;
    _error = null;
    _page = 0;
    _notify();

    try {
      final result = await _api.feed(
        channel: channel,
        tag: tag,
        keyword: keyword,
        sort: sort,
        page: 1,
        perPage: perPage,
      );

      notes
        ..clear()
        ..addAll(result.items);
      _page = result.page;
      _hasMore = result.hasMore;
      _error = null;

      if (loadChannels && result.channels.isNotEmpty) {
        channels
          ..clear()
          ..addAll(result.channels);
      }
    } on ApiException catch (error) {
      _error = error.message;
      _hasMore = false;
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;

    _loadingMore = true;
    _notify();

    try {
      final result = await _api.feed(
        channel: channel,
        tag: tag,
        keyword: keyword,
        sort: sort,
        page: _page + 1,
        perPage: perPage,
      );

      // 同一页重复返回时去重，避免翻页抖动导致重复卡片的 key 冲突
      final existing = notes.map((note) => note.id).toSet();
      notes.addAll(result.items.where((note) => !existing.contains(note.id)));
      _page = result.page;
      _hasMore = result.hasMore;
    } on ApiException catch (error) {
      _error = error.message;
    } finally {
      _loadingMore = false;
      _notify();
    }
  }

  /// 切换频道（「推荐」等价于不过滤）
  Future<void> setChannel(String? value) async {
    final next = (value == null || value.isEmpty || value == '推荐') ? null : value;
    if (next == channel) return;

    channel = next;
    notes.clear();
    _hasMore = true;
    _notify();
    await refresh();
  }

  Future<void> setKeyword(String? value) async {
    final next = (value == null || value.trim().isEmpty) ? null : value.trim();
    keyword = next;
    notes.clear();
    _hasMore = true;
    _notify();
    await refresh();
  }

  /// 点赞 / 取消：需要调用方先确认已登录
  Future<void> toggleLike(Note note) async {
    final index = notes.indexWhere((item) => item.id == note.id);
    if (index < 0) return;

    final target = notes[index];
    final nextLiked = !target.liked;
    final optimisticLikes = target.likes + (nextLiked ? 1 : -1);

    // 乐观更新：先改本地，失败再回滚
    notes[index] = target.copyWith(
      liked: nextLiked,
      likes: optimisticLikes < 0 ? 0 : optimisticLikes,
    );
    _notify();

    try {
      final likes = await _api.setLiked(target.id, liked: nextLiked);
      final current = notes.indexWhere((item) => item.id == note.id);
      if (current >= 0) {
        notes[current] = notes[current].copyWith(liked: nextLiked, likes: likes);
        _notify();
      }
    } on ApiException {
      // 点赞失败时回滚成点击前的状态，再把错误抛给页面提示
      final current = notes.indexWhere((item) => item.id == note.id);
      if (current >= 0) {
        notes[current] = target;
        _notify();
      }
      rethrow;
    }
  }

  /// 详情页点赞后回写列表，返回时卡片状态保持一致
  void syncNote(Note note) {
    final index = notes.indexWhere((item) => item.id == note.id);
    if (index < 0) return;

    notes[index] = note;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
