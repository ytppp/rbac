import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../state/feed_controller.dart';
import '../widgets/app_image.dart';
import '../widgets/avatar_bubble.dart';
import '../widgets/channel_bar.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/page_status.dart';
import 'note_detail_page.dart';
import 'search_page.dart';

/// 首页：品牌头 + 旅行横幅 + 频道栏 + 两列瀑布流。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with AutomaticKeepAliveClientMixin {
  FeedController? _feed;
  final _scroll = ScrollController();
  String _channel = '推荐';

  static const _heroImage =
      'https://trae-api-cn.mchost.guru/api/ide/v1/text_to_image?prompt=winding%20coastal%20road%20along%20turquoise%20ocean%2C%20golden%20hour%2C%20green%20mountains%2C%20cinematic%20travel%20photography%2C%20warm%20sunlight%2C%20no%20text&image_size=landscape_16_9';

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_feed == null) {
      _feed = FeedController(api: AppScope.of(context).notes)..refresh();
      _scroll.addListener(_onScroll);
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;

    // 距离底部 400px 就开始预加载，滚动手感更顺
    if (_scroll.position.pixels >=
        _scroll.position.maxScrollExtent - 400) {
      _feed?.loadMore();
    }
  }

  Future<void> _handleLike(Note note) async {
    if (!await ensureLoggedIn(context)) return;

    try {
      await _feed?.toggleLike(note);
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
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

  Future<void> _switchChannel(String channel) async {
    setState(() => _channel = channel);
    await _feed?.setChannel(channel);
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
    super.build(context);
    final feed = _feed;

    if (feed == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: feed,
      builder: (context, _) {
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: feed.refresh,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _Header(onSearch: _openSearch)),
              SliverToBoxAdapter(child: _HeroBanner(imageUrl: _heroImage)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ChannelBar(
                    channels: feed.channels,
                    selected: _channel,
                    onSelect: _switchChannel,
                  ),
                ),
              ),
              if (feed.loading && feed.notes.isEmpty)
                const SliverToBoxAdapter(child: PageLoading(text: '正在拾取沿途风景…'))
              else if (feed.error != null && feed.notes.isEmpty)
                SliverToBoxAdapter(
                  child: PageError(message: feed.error!, onRetry: feed.refresh),
                )
              else if (feed.isEmpty)
                const SliverToBoxAdapter(
                  child: PageEmpty(text: '这个频道还没有内容\n换个频道看看？'),
                )
              else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                    child: MasonryGrid(
                      notes: feed.notes,
                      onTap: _openNote,
                      onLike: _handleLike,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: LoadMoreFooter(
                  loading: feed.loadingMore,
                  hasMore: feed.hasMore,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SearchPage()),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Column(
          children: [
            Row(
              children: [
                const BrandMark(size: 32),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      '行迹',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        color: AppColors.ink1,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'TRACEMARK · 旅行手记',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.2,
                        color: AppColors.ink3,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                _HeaderAction(
                  icon: Icons.search,
                  onTap: onSearch,
                ),
              ],
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onSearch,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: Border.all(color: AppColors.line, width: 0.8),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.search, size: 17, color: AppColors.ink3),
                    SizedBox(width: 8),
                    Text(
                      '搜目的地、游记或作者',
                      style: TextStyle(fontSize: 13, color: AppColors.ink3),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, size: 19, color: AppColors.ink2),
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 138,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: imageUrl, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(gradient: AppGradients.hero),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'TRIP · ALBUM',
                      style: TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 2.4,
                        color: Color(0xCCFFFFFF),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '把行程画成地图\n把照片写成游记',
                      style: TextStyle(
                        fontSize: 19,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _HeroTag(icon: Icons.map_outlined, text: '路线'),
                        const SizedBox(width: 6),
                        _HeroTag(icon: Icons.photo_camera_outlined, text: '相册'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11, color: Colors.white)),
        ],
      ),
    );
  }
}
