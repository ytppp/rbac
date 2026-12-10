import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../models/session.dart';
import '../state/app_scope.dart';
import '../widgets/avatar_bubble.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/page_status.dart';
import 'note_detail_page.dart';

/// 作者主页：头像 / 昵称 / 内容数 + 其已发布内容。
class AuthorPage extends StatefulWidget {
  const AuthorPage({super.key, required this.authorId, required this.name});

  final int authorId;

  /// 从列表带过来，接口返回前先显示
  final String name;

  @override
  State<AuthorPage> createState() => _AuthorPageState();
}

class _AuthorPageState extends State<AuthorPage> {
  final _scroll = ScrollController();
  final List<Note> _notes = [];

  AuthorProfile? _author;
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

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
      final detail = await AppScope.of(context).profile.author(widget.authorId);

      if (!mounted) return;
      setState(() {
        _author = detail.author;
        _notes
          ..clear()
          ..addAll(detail.page.items);
        _page = detail.page.page;
        _hasMore = detail.page.hasMore;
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
      final detail = await AppScope.of(context)
          .profile
          .author(widget.authorId, page: _page + 1);

      if (!mounted) return;
      setState(() {
        _notes.addAll(detail.page.items);
        _page = detail.page.page;
        _hasMore = detail.page.hasMore;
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
        builder: (_) => NoteDetailPage(
          noteId: note.id,
          preview: note,
          onChanged: (updated) {
            if (!mounted) return;
            final index = _notes.indexWhere((item) => item.id == updated.id);
            if (index >= 0) setState(() => _notes[index] = updated);
          },
        ),
      ),
    );
  }

  Future<void> _handleLike(Note note) async {
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;
    final notesApi = AppScope.of(context).notes;

    try {
      final likes = await notesApi.setLiked(note.id, liked: !note.liked);
      if (!mounted) return;
      final index = _notes.indexWhere((item) => item.id == note.id);
      if (index >= 0) {
        setState(() {
          _notes[index] = note.copyWith(liked: !note.liked, likes: likes);
        });
      }
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final author = _author;

    return Scaffold(
      appBar: AppBar(title: Text(author?.name ?? widget.name)),
      body: _loading
          ? const PageLoading()
          : _error != null
              ? PageError(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                    child: Column(
                      children: [
                        _buildHeader(author),
                        const SizedBox(height: 16),
                        if (_notes.isEmpty)
                          const PageEmpty(text: '这位作者还没有发布内容')
                        else
                          MasonryGrid(
                            notes: _notes,
                            onTap: _openNote,
                            onLike: _handleLike,
                          ),
                        LoadMoreFooter(loading: _loadingMore, hasMore: _hasMore),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildHeader(AuthorProfile? author) {
    final name = author?.name ?? widget.name;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line, width: 0.8),
      ),
      child: Row(
        children: [
          AvatarBubble(
            name: name,
            avatarUrl: author?.avatarUrl,
            size: 52,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${author?.notesCount ?? 0} 篇游记',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.ink3),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: const Text(
              '行迹作者',
              style: TextStyle(fontSize: 10.5, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}
