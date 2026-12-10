/// 内容卡片 / 详情。
///
/// 字段命名与后端 `NoteSerializer` 保持一致：
/// `cover_url → cover`、`author_name → author`、`likes_count → likes`。
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.cover,
    required this.coverRatio,
    required this.author,
    required this.avatarColor,
    required this.likes,
    required this.channel,
    this.authorId,
    this.authorAvatar,
    this.pinned = false,
    this.recommended = false,
    this.featured = false,
    this.status = 'published',
    this.tags = const [],
    this.liked = false,
    this.favorited = false,
    this.content,
    this.sections = const [],
    this.updatedAt,
    this.scheduledAt,
  });

  final int id;
  final String title;
  final String cover;

  /// 封面宽高比（宽 / 高），用于瀑布流在图片加载前占位
  final double coverRatio;
  final String author;
  final int? authorId;
  final String? authorAvatar;
  final String avatarColor;
  final int likes;
  final String channel;
  final bool pinned;
  final bool recommended;
  final bool featured;

  /// published / archived / pending / draft ...
  final String status;
  final List<String> tags;
  final bool liked;
  final bool favorited;

  /// 仅详情接口返回
  final String? content;
  final List<NoteSection> sections;

  /// 后台内容接口（我发布的内容 / 草稿）返回的更新时间与排期时间
  final String? updatedAt;
  final String? scheduledAt;

  /// 状态中文文案，用于「我的发布」列表打标
  String get statusText {
    switch (status) {
      case 'draft':
        return '草稿';
      case 'pending':
        return '待审核';
      case 'published':
        return '已发布';
      case 'rejected':
        return '已驳回';
      case 'archived':
        return '已下架';
      case 'scheduled':
        return '已排期';
      default:
        return status;
    }
  }

  /// 可以编辑的状态：草稿 / 被驳回 / 待审 / 已发布（已发布编辑后需重新审核）
  bool get editable =>
      const ['draft', 'rejected', 'pending', 'published', 'scheduled'].contains(status);

  factory Note.fromJson(Map<String, dynamic> json) {
    final rawAvatar = json['author_avatar'] as String?;

    return Note(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      // 公开接口叫 cover，后台 /admin/notes 叫 cover_url，两处都能解析
      cover: (json['cover'] ?? json['cover_url'])?.toString() ?? '',
      coverRatio: (json['cover_ratio'] as num?)?.toDouble() ?? 0.75,
      author: (json['author'] ?? json['author_name'])?.toString() ?? '匿名',
      authorId: (json['author_id'] as num?)?.toInt(),
      authorAvatar: (rawAvatar == null || rawAvatar.isEmpty) ? null : rawAvatar,
      avatarColor: json['avatar_color']?.toString() ?? '#0E7C86',
      likes: ((json['likes'] ?? json['likes_count']) as num?)?.toInt() ?? 0,
      channel: json['channel']?.toString() ?? '',
      pinned: json['pinned'] == true,
      recommended: json['recommended'] == true,
      featured: json['featured'] == true,
      status: json['status']?.toString() ?? 'published',
      tags: (json['tags'] as List?)?.map((tag) => tag.toString()).toList() ?? const [],
      liked: json['liked'] == true,
      favorited: json['favorited'] == true,
      content: json['content']?.toString(),
      sections: (json['sections'] as List?)
              ?.whereType<Map>()
              .map((item) => NoteSection.fromJson(item.cast<String, dynamic>()))
              .toList() ??
          const [],
      updatedAt: json['updated_at']?.toString(),
      scheduledAt: json['scheduled_at']?.toString(),
    );
  }

  Note copyWith({int? likes, bool? liked, bool? favorited}) {
    return Note(
      id: id,
      title: title,
      cover: cover,
      coverRatio: coverRatio,
      author: author,
      authorId: authorId,
      authorAvatar: authorAvatar,
      avatarColor: avatarColor,
      likes: likes ?? this.likes,
      channel: channel,
      pinned: pinned,
      recommended: recommended,
      featured: featured,
      status: status,
      tags: tags,
      liked: liked ?? this.liked,
      favorited: favorited ?? this.favorited,
      content: content,
      sections: sections,
      updatedAt: updatedAt,
      scheduledAt: scheduledAt,
    );
  }
}

/// 行程分段：编辑器里写的「一段路 + 一组图 + 一段文字」
class NoteSection {
  const NoteSection({
    required this.title,
    required this.content,
    required this.images,
    this.type,
    this.duration,
    this.completed,
    this.originName,
    this.destinationName,
  });

  final String title;
  final String content;
  final List<String> images;

  /// none / driving / walking / train / flight ...
  final String? type;
  final String? duration;
  final bool? completed;
  final String? originName;
  final String? destinationName;

  bool get hasTrip => (type ?? 'none') != 'none' && originName != null;

  factory NoteSection.fromJson(Map<String, dynamic> json) {
    final origin = (json['origin'] as Map?)?.cast<String, dynamic>();
    final destination = (json['destination'] as Map?)?.cast<String, dynamic>();

    return NoteSection(
      title: json['title']?.toString().trim() ?? '',
      content: json['content']?.toString() ?? '',
      images: (json['images'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      type: json['type']?.toString(),
      duration: json['duration']?.toString(),
      completed: json['completed'] == null ? null : json['completed'] == true,
      originName: origin?['name']?.toString(),
      destinationName: destination?['name']?.toString(),
    );
  }
}

/// 频道（含「推荐」虚拟频道，id 为 null）
class ChannelInfo {
  const ChannelInfo({this.id, required this.name, this.icon = ''});

  final int? id;
  final String name;
  final String icon;

  factory ChannelInfo.fromJson(Map<String, dynamic> json) {
    return ChannelInfo(
      id: (json['id'] as num?)?.toInt(),
      name: json['name']?.toString() ?? '',
      icon: json['icon']?.toString() ?? '',
    );
  }
}

/// 首页 / 搜索 / 频道页的列表响应
class FeedPage {
  const FeedPage({
    required this.items,
    required this.channels,
    required this.page,
    required this.totalPages,
    required this.total,
  });

  final List<Note> items;
  final List<ChannelInfo> channels;
  final int page;
  final int totalPages;
  final int total;

  bool get hasMore => page < totalPages;

  const FeedPage.empty()
      : items = const [],
        channels = const [],
        page = 1,
        totalPages = 0,
        total = 0;

  factory FeedPage.fromJson(Map<String, dynamic> json) {
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {};

    return FeedPage(
      items: ((json['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((item) => Note.fromJson(item.cast<String, dynamic>()))
          .toList(),
      channels: ((json['channels'] as List?) ?? const [])
          .whereType<Map>()
          .map((item) => ChannelInfo.fromJson(item.cast<String, dynamic>()))
          .toList(),
      page: (meta['page'] as num?)?.toInt() ?? 1,
      totalPages: (meta['total_pages'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? 0,
    );
  }
}
