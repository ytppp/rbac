import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/comment.dart';
import '../state/app_scope.dart';
import 'avatar_bubble.dart';
import 'page_status.dart';

/// 评论面板：底部弹出，列表 + 楼中楼 + 输入框。
///
/// 打开时把最新的评论总数回传给详情页（关闭时通过 [Navigator.pop]）。
class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    super.key,
    required this.noteId,
    required this.initialCount,
  });

  final int noteId;
  final int initialCount;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  List<Comment> _comments = [];
  late int _total = widget.initialCount;

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _sending = false;
  int _page = 1;
  String? _error;
  Comment? _replyTo;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 120 &&
        _hasMore &&
        !_loadingMore) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result =
          await AppScope.of(context).comments.list(widget.noteId, page: 1);

      if (!mounted) return;
      setState(() {
        _comments = result.items;
        _total = result.total;
        _page = result.page;
        _hasMore = result.hasMore;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);

    try {
      final result = await AppScope.of(context)
          .comments
          .list(widget.noteId, page: _page + 1);

      if (!mounted) return;
      setState(() {
        _comments = [..._comments, ...result.items];
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;

    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;
    final commentsApi = AppScope.of(context).comments;

    final parentId = _replyTo?.id;
    setState(() => _sending = true);

    try {
      final created = await commentsApi.create(
            widget.noteId,
            content: text,
            parentId: parentId,
          );

      if (!mounted) return;
      setState(() {
        _sending = false;
        _replyTo = null;
        _total += 1;

        final parentIndex =
            parentId == null ? -1 : _comments.indexWhere((item) => item.id == parentId);
        if (parentIndex >= 0) {
          // 回复：挂到父评论的楼中楼下，不打断顶层时间线
          final parent = _comments[parentIndex];
          _comments[parentIndex] = parent.copyWith(
            replies: [...parent.replies, created],
          );
        } else {
          _comments = [created, ..._comments];
        }
      });

      _input.clear();
      _focus.unfocus();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showToast(context, error.message);
    }
  }

  Future<void> _toggleLike(Comment comment, {int? parentId}) async {
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;
    final commentsApi = AppScope.of(context).comments;

    try {
      final likes = await commentsApi.setLiked(comment.id, liked: !comment.liked);
      if (!mounted) return;
      setState(() {
        final updated = comment.copyWith(liked: !comment.liked, likes: likes);
        _replaceComment(updated, parentId: parentId);
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  void _replaceComment(Comment updated, {int? parentId}) {
    if (parentId == null) {
      final index = _comments.indexWhere((item) => item.id == updated.id);
      if (index >= 0) _comments[index] = updated;
      return;
    }

    final parentIndex = _comments.indexWhere((item) => item.id == parentId);
    if (parentIndex < 0) return;

    final parent = _comments[parentIndex];
    _comments[parentIndex] = parent.copyWith(
      replies: parent.replies
          .map((reply) => reply.id == updated.id ? updated : reply)
          .toList(),
    );
  }

  Future<void> _delete(Comment comment, {int? parentId}) async {
    final commentsApi = AppScope.of(context).comments;
    final ok = await confirmDialog(
      context,
      title: '删除这条评论？',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;

    try {
      await commentsApi.delete(comment.id);

      if (!mounted) return;
      setState(() {
        _total = _total > 0 ? _total - 1 : 0;
        if (parentId == null) {
          _comments.removeWhere((item) => item.id == comment.id);
        } else {
          final parentIndex = _comments.indexWhere((item) => item.id == parentId);
          if (parentIndex >= 0) {
            final parent = _comments[parentIndex];
            _comments[parentIndex] = parent.copyWith(
              replies: parent.replies.where((r) => r.id != comment.id).toList(),
            );
          }
        }
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  void _startReply(Comment comment) {
    setState(() => _replyTo = comment);
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final height = MediaQuery.sizeOf(context).height * 0.8;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  Text(
                    '评论 $_total',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink1,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(_total),
                    icon: const Icon(Icons.close, size: 20, color: AppColors.ink3),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(child: _buildList(auth.isLoggedIn)),
            _buildInput(auth.isLoggedIn),
          ],
        ),
      ),
    );
  }

  Widget _buildList(bool loggedIn) {
    if (_loading) return const PageLoading();
    if (_error != null) return PageError(message: _error!, onRetry: _load);
    if (_comments.isEmpty) {
      return const PageEmpty(
        text: '还没有评论\n来抢第一个沙发',
        icon: Icons.mode_comment_outlined,
      );
    }

    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: _comments.length + (_loadingMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        if (index >= _comments.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.ink3),
              ),
            ),
          );
        }

        final comment = _comments[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CommentRow(
              comment: comment,
              onLike: () => _toggleLike(comment),
              onReply: () => _startReply(comment),
              onDelete: comment.mine ? () => _delete(comment) : null,
            ),
            if (comment.replies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 38, top: 10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      for (final reply in comment.replies)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _CommentRow(
                            comment: reply,
                            compact: true,
                            onLike: () => _toggleLike(reply, parentId: comment.id),
                            onReply: () => _startReply(reply),
                            onDelete: reply.mine
                                ? () => _delete(reply, parentId: comment.id)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildInput(bool loggedIn) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: loggedIn ? _buildField() : _buildLoginHint(),
        ),
      ),
    );
  }

  Widget _buildField() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_replyTo != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Text(
                  '回复 @${_replyTo!.authorName}',
                  style: const TextStyle(fontSize: 12, color: AppColors.ink3),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => setState(() => _replyTo = null),
                  child: const Icon(Icons.close, size: 13, color: AppColors.ink3),
                ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 90),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  maxLines: null,
                  minLines: 1,
                  maxLength: 500,
                  style: const TextStyle(fontSize: 13.5, color: AppColors.ink1, height: 1.5),
                  decoration: const InputDecoration(
                    counterText: '',
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                    hintText: '说点什么…',
                    hintStyle: TextStyle(fontSize: 13, color: AppColors.ink3),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sending ? null : _send,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _sending ? AppColors.ink3 : AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: _sending
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 17, color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoginHint() {
    return GestureDetector(
      onTap: () async {
        if (await ensureLoggedIn(context) && mounted) setState(() {});
      },
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          '登录后参与评论',
          style: TextStyle(fontSize: 13.5, color: AppColors.primary, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.onLike,
    required this.onReply,
    this.onDelete,
    this.compact = false,
  });

  final Comment comment;
  final VoidCallback onLike;
  final VoidCallback onReply;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 22.0 : 30.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AvatarBubble(
          name: comment.authorName,
          avatarUrl: comment.authorAvatar,
          size: size,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    comment.authorName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeAgo(comment.createdAt),
                    style: const TextStyle(fontSize: 10.5, color: AppColors.ink3),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                comment.content,
                style: TextStyle(
                  fontSize: compact ? 13 : 13.5,
                  height: 1.55,
                  color: AppColors.ink1,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  GestureDetector(
                    onTap: onLike,
                    child: Row(
                      children: [
                        Icon(
                          comment.liked ? Icons.favorite : Icons.favorite_border,
                          size: 12,
                          color: comment.liked ? AppColors.accent : AppColors.ink3,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          comment.likes > 0 ? formatCount(comment.likes) : '赞',
                          style: TextStyle(
                            fontSize: 11,
                            color: comment.liked ? AppColors.accent : AppColors.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: onReply,
                    child: const Text(
                      '回复',
                      style: TextStyle(fontSize: 11, color: AppColors.ink3),
                    ),
                  ),
                  if (onDelete != null) ...[
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: onDelete,
                      child: const Text(
                        '删除',
                        style: TextStyle(fontSize: 11, color: AppColors.ink3),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
