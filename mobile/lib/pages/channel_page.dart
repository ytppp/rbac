import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../state/feed_controller.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/page_status.dart';
import 'note_detail_page.dart';

/// 频道页 / 标签页：按频道或标签聚合内容，默认按热门排序。
///
/// 与社区端的 `/channel/:name`、`/tag/:name` 对应，都走同一个公开列表接口。
class ChannelPage extends StatefulWidget {
  const ChannelPage({
    super.key,
    required this.title,
    this.channel,
    this.tag,
    this.sort = 'hot',
  });

  final String title;
  final String? channel;
  final String? tag;
  final String? sort;

  @override
  State<ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<ChannelPage> {
  FeedController? _feed;
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_feed == null) {
      _feed = FeedController(
        api: AppScope.of(context).notes,
        channel: widget.channel,
        tag: widget.tag,
        sort: widget.sort,
        loadChannels: false,
      )..refresh();
      _scroll.addListener(_onScroll);
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _feed?.loadMore();
    }
  }

  Future<void> _openNote(Note note) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(
          noteId: note.id,
          preview: note,
          onChanged: (updated) => _feed?.syncNote(updated),
        ),
      ),
    );
  }

  Future<void> _handleLike(Note note) async {
    if (!await ensureLoggedIn(context)) return;

    try {
      await _feed?.toggleLike(note);
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _feed?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: feed == null
          ? const PageLoading()
          : AnimatedBuilder(
              animation: feed,
              builder: (context, _) {
                if (feed.loading && feed.notes.isEmpty) {
                  return const PageLoading();
                }
                if (feed.error != null && feed.notes.isEmpty) {
                  return PageError(message: feed.error!, onRetry: feed.refresh);
                }
                if (feed.isEmpty) {
                  return const PageEmpty(text: '这个聚合页还没有内容');
                }

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: feed.refresh,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    child: Column(
                      children: [
                        MasonryGrid(
                          notes: feed.notes,
                          onTap: _openNote,
                          onLike: _handleLike,
                        ),
                        LoadMoreFooter(
                          loading: feed.loadingMore,
                          hasMore: feed.hasMore,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
