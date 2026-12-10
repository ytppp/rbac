import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/app_notification.dart';
import '../state/app_scope.dart';
import '../widgets/avatar_bubble.dart';
import '../widgets/page_status.dart';
import 'login_page.dart';
import 'note_detail_page.dart';

/// 消息：站内通知列表，点开自动标记已读。
///
/// 只有 comment / like / review 会跳转到内容详情；
/// report / warn 属于审核结果通知，内容可能已下架，只标已读不跳转。
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();
  final List<AppNotification> _items = [];

  int _unread = 0;
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 150) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    final auth = AppScope.of(context).auth;
    if (!auth.isLoggedIn) {
      setState(() {
        _loading = false;
        _error = null;
        _items.clear();
        _unread = 0;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await AppScope.of(context).notifications.list(page: 1);

      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(result.items);
        _unread = result.unread;
        _page = result.page;
        _hasMore = result.hasMore;
        _loading = false;
      });
      AppScope.of(context).unread.value = result.unread;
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
      final result = await AppScope.of(context).notifications.list(page: _page + 1);

      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _readAll() async {
    try {
      final unread = await AppScope.of(context).notifications.readAll();

      if (!mounted) return;
      setState(() {
        _unread = unread;
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].copyWith(read: true);
        }
      });
      AppScope.of(context).unread.value = unread;
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  Future<void> _open(AppNotification item) async {
    if (!item.read) {
      try {
        final unread = await AppScope.of(context).notifications.read(item.id);
        if (!mounted) return;
        setState(() {
          _unread = unread;
          final index = _items.indexWhere((element) => element.id == item.id);
          if (index >= 0) _items[index] = item.copyWith(read: true);
        });
        AppScope.of(context).unread.value = unread;
      } on ApiException catch (_) {
        // 已读失败不拦跳转
      }
    }

    if (!item.canOpenNote || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(noteId: item.noteId!),
      ),
    );
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final auth = AppScope.of(context).auth;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.page,
          appBar: AppBar(
            title: Row(
              children: [
                const Text('消息'),
                if (_unread > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$_unread',
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              if (auth.isLoggedIn && _unread > 0)
                TextButton(
                  onPressed: _readAll,
                  child: const Text('全部已读', style: TextStyle(fontSize: 12.5)),
                ),
            ],
          ),
          body: _buildBody(auth.isLoggedIn),
        );
      },
    );
  }

  Widget _buildBody(bool loggedIn) {
    if (!loggedIn) {
      return PageEmpty(
        text: '登录后查看评论、点赞和审核通知',
        icon: Icons.notifications_none,
        action: FilledButton(
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LoginPage()),
            );
            if (mounted) _load();
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(140, 42),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('去登录'),
        ),
      );
    }

    if (_loading) return const PageLoading();
    if (_error != null) return PageError(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const PageEmpty(
        text: '暂时没有新消息\n有人评论或点赞时会通知你',
        icon: Icons.mark_email_read_outlined,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        itemCount: _items.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index >= _items.length) {
            return LoadMoreFooter(loading: _loadingMore, hasMore: _hasMore);
          }

          final item = _items[index];
          return _NotificationTile(item: item, onTap: () => _open(item));
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  IconData get _icon {
    switch (item.action) {
      case 'comment':
        return Icons.mode_comment_outlined;
      case 'like':
        return Icons.favorite_border;
      case 'review':
        return Icons.verified_outlined;
      case 'report':
        return Icons.flag_outlined;
      case 'warn':
        return Icons.warning_amber_outlined;
      case 'follow':
        return Icons.person_add_alt;
      default:
        return Icons.campaign_outlined;
    }
  }

  Color get _iconColor {
    switch (item.action) {
      case 'like':
        return AppColors.accent;
      case 'review':
      case 'report':
      case 'warn':
        return AppColors.primary;
      default:
        return AppColors.ink2;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: item.read ? AppColors.card : const Color(0xFFFBF7EE),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              item.actorName == null
                  ? Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_icon, size: 18, color: _iconColor),
                    )
                  : AvatarBubble(
                      name: item.actorName!,
                      avatarUrl: item.actorAvatar,
                      size: 36,
                    ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink1,
                            ),
                          ),
                        ),
                        if (!item.read)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: AppColors.ink2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          timeAgo(item.createdAt),
                          style: const TextStyle(fontSize: 10.5, color: AppColors.ink3),
                        ),
                        if (item.noteTitle != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '「${item.noteTitle}」',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.ink3,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (item.canOpenNote)
                const Padding(
                  padding: EdgeInsets.only(left: 6, top: 8),
                  child: Icon(Icons.chevron_right, size: 16, color: AppColors.ink3),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
