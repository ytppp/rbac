import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../state/feed_controller.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/page_status.dart';
import 'channel_page.dart';
import 'note_detail_page.dart';

/// 发现（tab）：搜索 + 最近搜索 + 频道入口 + 热门游记。
class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SafeArea(bottom: false, child: DiscoverBody());
  }
}

/// 搜索页与发现页共用的主体：
/// 输入关键词后展示结果，清空关键词回到「热门」视图。
class DiscoverBody extends StatefulWidget {
  const DiscoverBody({
    super.key,
    this.autofocus = false,
    this.showBack = false,
  });

  final bool autofocus;

  /// 从首页搜索框进入（独立页面）时显示返回键
  final bool showBack;

  @override
  State<DiscoverBody> createState() => _DiscoverBodyState();
}

class _DiscoverBodyState extends State<DiscoverBody> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  Timer? _debounce;
  FeedController? _hot;
  FeedController? _search;
  String _keyword = '';
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_hot == null) {
      final scope = AppScope.of(context);
      _hot = FeedController(api: scope.notes, sort: 'hot')..refresh();
      _recent = scope.tokens.recentSearches;
    }
  }

  void _onChanged(String value) {
    // 先刷新一次，让输入框右侧的「清除」按钮即时出现 / 消失
    setState(() {});

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final keyword = value.trim();
      if (keyword == _keyword) return;

      setState(() => _keyword = keyword);
      if (keyword.isEmpty) {
        _search?.dispose();
        _search = null;
        return;
      }

      _search?.dispose();
      _search = FeedController(
        api: AppScope.of(context).notes,
        keyword: keyword,
        loadChannels: false,
      )..refresh();

      setState(() {});
    });
  }

  Future<void> _submit(String value) async {
    final keyword = value.trim();
    if (keyword.isEmpty) return;

    await AppScope.of(context).tokens.pushRecentSearch(keyword);
    if (!mounted) return;
    setState(() => _recent = AppScope.of(context).tokens.recentSearches);

    _debounce?.cancel();
    setState(() => _keyword = keyword);
    _search?.dispose();
    _search = FeedController(
      api: AppScope.of(context).notes,
      keyword: keyword,
      loadChannels: false,
    )..refresh();
    setState(() {});
  }

  Future<void> _clearRecent() async {
    await AppScope.of(context).tokens.clearRecentSearches();
    if (!mounted) return;
    setState(() => _recent = const []);
  }

  Future<void> _openNote(Note note) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(
          noteId: note.id,
          preview: note,
          onChanged: (updated) {
            _hot?.syncNote(updated);
            _search?.syncNote(updated);
          },
        ),
      ),
    );
  }

  Future<void> _handleLike(Note note, FeedController? feed) async {
    if (!await ensureLoggedIn(context)) return;

    try {
      await feed?.toggleLike(note);
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  void _openChannel(String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChannelPage(title: name, channel: name),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    _focus.dispose();
    _hot?.dispose();
    _search?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopBar(),
        Expanded(
          child: _keyword.isEmpty ? _buildHot() : _buildResults(),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          if (widget.showBack) ...[
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new, size: 18),
              color: AppColors.ink1,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(color: AppColors.line, width: 0.8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 17, color: AppColors.ink3),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: _focus,
                      autofocus: widget.autofocus,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: _submit,
                      style: const TextStyle(fontSize: 14, color: AppColors.ink1),
                      decoration: const InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: '搜目的地、游记或作者',
                        hintStyle: TextStyle(fontSize: 13.5, color: AppColors.ink3),
                      ),
                    ),
                  ),
                  if (_input.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _input.clear();
                        _onChanged('');
                        setState(() {});
                      },
                      child: const Icon(Icons.cancel, size: 15, color: AppColors.ink3),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHot() {
    final hot = _hot;
    if (hot == null) return const PageLoading();

    return AnimatedBuilder(
      animation: hot,
      builder: (context, _) {
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: hot.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            children: [
              if (_recent.isNotEmpty) _buildRecent(),
              _buildChannelEntry(hot),
              const SizedBox(height: 6),
              Row(
                children: const [
                  Icon(Icons.local_fire_department, size: 16, color: AppColors.accent),
                  SizedBox(width: 5),
                  Text(
                    '本周热门',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (hot.loading && hot.notes.isEmpty)
                const PageLoading()
              else if (hot.error != null && hot.notes.isEmpty)
                PageError(message: hot.error!, onRetry: hot.refresh)
              else if (hot.isEmpty)
                const PageEmpty(text: '暂时还没有热门内容')
              else
                MasonryGrid(
                  notes: hot.notes,
                  onTap: _openNote,
                  onLike: (note) => _handleLike(note, hot),
                ),
              LoadMoreFooter(loading: hot.loadingMore, hasMore: hot.hasMore),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '最近搜索',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink1),
            ),
            const Spacer(),
            GestureDetector(
              onTap: _clearRecent,
              child: const Text(
                '清空',
                style: TextStyle(fontSize: 12, color: AppColors.ink3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _recent
              .map(
                (keyword) => GestureDetector(
                  onTap: () {
                    _input.text = keyword;
                    _submit(keyword);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: Text(
                      keyword,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.ink2),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildChannelEntry(FeedController hot) {
    if (hot.channels.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '探索频道',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink1),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: hot.channels
              .where((channel) => channel.name != '推荐')
              .map(
                (channel) => GestureDetector(
                  onTap: () => _openChannel(channel.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      border: Border.all(color: AppColors.line, width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (channel.icon.isNotEmpty) ...[
                          Text(channel.icon, style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          channel.name,
                          style: const TextStyle(fontSize: 13, color: AppColors.ink2),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildResults() {
    final search = _search;
    if (search == null) return const PageLoading();

    return AnimatedBuilder(
      animation: search,
      builder: (context, _) {
        if (search.loading && search.notes.isEmpty) {
          return const PageLoading(text: '正在搜索…');
        }
        if (search.error != null && search.notes.isEmpty) {
          return PageError(message: search.error!, onRetry: search.refresh);
        }
        if (search.isEmpty) {
          return PageEmpty(
            text: '没有找到「$_keyword」相关的内容\n换个词试试',
            icon: Icons.search_off,
          );
        }

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: search.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            children: [
              Text(
                '找到 ${search.notes.length} 条与「$_keyword」相关的内容',
                style: const TextStyle(fontSize: 12, color: AppColors.ink3),
              ),
              const SizedBox(height: 10),
              MasonryGrid(
                notes: search.notes,
                onTap: _openNote,
                onLike: (note) => _handleLike(note, search),
              ),
              LoadMoreFooter(loading: search.loadingMore, hasMore: search.hasMore),
            ],
          ),
        );
      },
    );
  }
}
