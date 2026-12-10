import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/markdown.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../widgets/app_image.dart';
import '../widgets/avatar_bubble.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/image_preview_page.dart';
import '../widgets/page_status.dart';
import 'author_page.dart';
import 'channel_page.dart';

/// 内容详情：封面 + 标题 + 正文分段 + 行程段 + 底部互动栏。
class NoteDetailPage extends StatefulWidget {
  const NoteDetailPage({
    super.key,
    required this.noteId,
    this.preview,
    this.onChanged,
  });

  final int noteId;

  /// 从列表点进来时带上的数据，先渲染再静默补详情，减少白屏
  final Note? preview;

  /// 点赞 / 收藏后回传，让列表卡片保持同步
  final ValueChanged<Note>? onChanged;

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  Note? _note;
  String? _error;
  bool _loading = false;
  bool _liking = false;
  bool _favoriting = false;
  int _commentCount = 0;

  @override
  void initState() {
    super.initState();
    _note = widget.preview;
    _loading = widget.preview == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final note = await AppScope.of(context).notes.detail(widget.noteId);

      if (!mounted) return;
      setState(() {
        _note = note;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  void _update(Note note) {
    if (!mounted) return;
    setState(() => _note = note);
    widget.onChanged?.call(note);
  }

  Future<void> _toggleLike() async {
    final note = _note;
    if (note == null || _liking) return;
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;
    final notesApi = AppScope.of(context).notes;

    setState(() => _liking = true);
    final next = !note.liked;

    try {
      final likes = await notesApi.setLiked(note.id, liked: next);
      _update(note.copyWith(liked: next, likes: likes));
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final note = _note;
    if (note == null || _favoriting) return;
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;
    final notesApi = AppScope.of(context).notes;

    setState(() => _favoriting = true);

    try {
      final favorited =
          await notesApi.setFavorited(note.id, favorited: !note.favorited);

      _update(note.copyWith(favorited: favorited));
      if (mounted) showToast(context, favorited ? '已加入收藏' : '已取消收藏');
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _favoriting = false);
    }
  }

  Future<void> _openComments() async {
    final total = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(
        noteId: widget.noteId,
        initialCount: _commentCount,
      ),
    );

    if (total != null && mounted) {
      setState(() => _commentCount = total);
    }
  }

  Future<void> _report() async {
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;

    const reasons = ['内容违规', '垃圾广告', '侵犯权益', '其他问题'];
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '举报内容',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            for (final item in reasons)
              ListTile(
                title: Text(item, style: const TextStyle(fontSize: 14)),
                trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.ink3),
                onTap: () => Navigator.of(context).pop(item),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (reason == null || !mounted) return;

    try {
      await AppScope.of(context).notes.report(widget.noteId, reason: reason);
      if (mounted) showToast(context, '已提交举报，我们会尽快处理');
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = _note;

    if (note == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _loading
            ? const PageLoading()
            : PageError(message: _error ?? '内容不存在或已下架', onRetry: _load),
      );
    }

    return Scaffold(
      body: _buildBody(note),
      bottomNavigationBar: _buildActionBar(note),
    );
  }

  Widget _buildBody(Note note) {
    final ratio = note.coverRatio <= 0 ? 0.75 : note.coverRatio.clamp(0.4, 2.4);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final coverHeight = (screenWidth / ratio).clamp(200.0, 460.0);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: coverHeight,
          backgroundColor: AppColors.page,
          surfaceTintColor: Colors.transparent,
          leading: Padding(
            padding: const EdgeInsets.all(6),
            child: _RoundIconButton(
              icon: Icons.arrow_back_ios_new,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, size: 20, color: AppColors.ink1),
                color: AppColors.card,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'report') _report();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'report',
                    child: Text('举报', style: TextStyle(fontSize: 13.5)),
                  ),
                ],
              ),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: AppImage(url: note.cover, fit: BoxFit.cover),
          ),
        ),
        SliverToBoxAdapter(child: _buildContent(note)),
      ],
    );
  }

  Widget _buildContent(Note note) {
    final blocks = markdownToBlocks(note.content);

    return Container(
      color: AppColors.page,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChannelPage(title: note.channel, channel: note.channel),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                note.channel,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            note.title,
            style: const TextStyle(
              fontSize: 21,
              height: 1.38,
              fontWeight: FontWeight.w700,
              color: AppColors.ink1,
            ),
          ),
          const SizedBox(height: 14),
          _buildAuthorRow(note),
          if (note.tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: note.tags
                  .map(
                    (tag) => GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChannelPage(title: '#$tag', tag: tag),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                        ),
                        child: Text(
                          '#$tag',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.ink2),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 14),
          ...blocks.map(_buildBlock),
          if (note.sections.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final section in note.sections) _buildSection(section),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.copyright_outlined, size: 14, color: AppColors.ink3),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '内容由作者「${note.author}」发布，转载请注明出处',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.ink3, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthorRow(Note note) {
    return Row(
      children: [
        GestureDetector(
          onTap: note.authorId == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AuthorPage(
                        authorId: note.authorId!,
                        name: note.author,
                      ),
                    ),
                  ),
          child: Row(
            children: [
              AvatarBubble(
                name: note.author,
                avatarUrl: note.authorAvatar,
                colorHex: note.avatarColor,
                size: 26,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.author,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note.authorId == null ? '行迹作者' : '查看作者主页',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.ink3),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Spacer(),
        const Icon(Icons.favorite_border, size: 13, color: AppColors.ink3),
        const SizedBox(width: 4),
        Text(
          formatCount(note.likes),
          style: const TextStyle(fontSize: 11.5, color: AppColors.ink3),
        ),
      ],
    );
  }

  Widget _buildBlock(MdBlock block) {
    if (block.heading) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 15,
              margin: const EdgeInsets.only(top: 4, right: 8),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Text(
                block.text,
                style: const TextStyle(
                  fontSize: 15.5,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink1,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (block.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              block.text,
              style: const TextStyle(fontSize: 14.5, height: 1.85, color: AppColors.ink2),
            ),
          ),
        if (block.images.isNotEmpty) _buildImages(block.images),
      ],
    );
  }

  Widget _buildImages(List<String> images) {
    final columns = images.length == 1 ? 1 : 2;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 2),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: images.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: columns == 1 ? 4 / 3 : 1,
        ),
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ImagePreviewPage(urls: images, initialIndex: index),
              ),
            ),
            child: AppImage(url: images[index], radius: 10, fit: BoxFit.cover),
          );
        },
      ),
    );
  }

  Widget _buildSection(NoteSection section) {
    final blocks = markdownToBlocks(section.content);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (section.title.isNotEmpty) ...[
            Text(
              section.title,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink1,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (section.hasTrip) _buildTripRow(section),
          ...blocks.map(_buildBlock),
          if (section.images.isNotEmpty) _buildImages(section.images),
        ],
      ),
    );
  }

  Widget _buildTripRow(NoteSection section) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.route_outlined, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${section.originName} → ${section.destinationName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.primaryDark),
            ),
          ),
          if ((section.duration ?? '').isNotEmpty)
            Text(
              section.duration!,
              style: const TextStyle(fontSize: 11, color: AppColors.primary),
            ),
        ],
      ),
    );
  }

  Widget _buildActionBar(Note note) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.line, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Expanded(
                child: GestureDetector(
                  onTap: _openComments,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.mode_comment_outlined, size: 15, color: AppColors.ink3),
                        const SizedBox(width: 7),
                        Text(
                          _commentCount > 0 ? '$_commentCount 条评论' : '写评论…',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.ink3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _ActionButton(
                icon: note.liked ? Icons.favorite : Icons.favorite_border,
                color: note.liked ? AppColors.accent : AppColors.ink2,
                label: formatCount(note.likes),
                onTap: _toggleLike,
              ),
              _ActionButton(
                icon: note.favorited ? Icons.bookmark : Icons.bookmark_border,
                color: note.favorited ? AppColors.primary : AppColors.ink2,
                label: note.favorited ? '已收藏' : '收藏',
                onTap: _toggleFavorite,
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: color)),
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.85),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 15, color: AppColors.ink1),
        ),
      ),
    );
  }
}
