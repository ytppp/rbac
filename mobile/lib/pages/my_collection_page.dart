import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/page_status.dart';
import 'note_detail_page.dart';

enum CollectionType { favorites, likes }

/// 我的收藏 / 我点赞的。两者的数据形态一致，用一个页面按类型取接口。
class MyCollectionPage extends StatefulWidget {
  const MyCollectionPage({super.key, required this.type});

  final CollectionType type;

  @override
  State<MyCollectionPage> createState() => _MyCollectionPageState();
}

class _MyCollectionPageState extends State<MyCollectionPage> {
  final _scroll = ScrollController();
  final List<Note> _notes = [];

  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  String get _title =>
      widget.type == CollectionType.favorites ? '我的收藏' : '我点赞的';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final me = AppScope.of(context).me;
      final page = widget.type == CollectionType.favorites
          ? await me.favorites(page: 1)
          : await me.likes(page: 1);

      if (!mounted) return;
      setState(() {
        _notes
          ..clear()
          ..addAll(page.items);
        _page = page.page;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;

    setState(() => _loadingMore = true);

    try {
      final me = AppScope.of(context).me;
      final page = widget.type == CollectionType.favorites
          ? await me.favorites(page: _page + 1)
          : await me.likes(page: _page + 1);

      if (!mounted) return;
      setState(() {
        _notes.addAll(page.items);
        _page = page.page;
        _hasMore = page.hasMore;
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _openNote(Note note) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(noteId: note.id, preview: note),
      ),
    );
    // 详情页里可能取消收藏 / 取消点赞，回来重新拉一次最稳
    await _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const PageLoading();
    if (_error != null) return PageError(message: _error!, onRetry: _load);
    if (_notes.isEmpty) {
      return PageEmpty(
        text: widget.type == CollectionType.favorites
            ? '还没有收藏的游记\n看到喜欢的点一下书签'
            : '还没有点过赞的内容',
        icon: widget.type == CollectionType.favorites
            ? Icons.bookmark_border
            : Icons.favorite_border,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: SingleChildScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Column(
          children: [
            MasonryGrid(
              notes: _notes,
              onTap: _openNote,
              onLike: (note) => _openNote(note),
            ),
            LoadMoreFooter(loading: _loadingMore, hasMore: _hasMore),
          ],
        ),
      ),
    );
  }
}
