/// 评论（顶层带一层楼中楼回复，后端不再继续嵌套）
class Comment {
  const Comment({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.likes,
    required this.liked,
    required this.mine,
    required this.authorName,
    this.authorId,
    this.authorAvatar,
    this.replies = const [],
  });

  final int id;
  final String content;
  final String? createdAt;
  final int likes;
  final bool liked;

  /// 是否自己的评论：决定能否删除
  final bool mine;
  final int? authorId;
  final String authorName;
  final String? authorAvatar;
  final List<Comment> replies;

  factory Comment.fromJson(Map<String, dynamic> json) {
    final author = (json['author'] as Map?)?.cast<String, dynamic>() ?? const {};
    final avatar = author['avatar_url']?.toString();

    return Comment(
      id: (json['id'] as num?)?.toInt() ?? 0,
      content: json['content']?.toString() ?? '',
      createdAt: json['created_at']?.toString(),
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      liked: json['liked'] == true,
      mine: json['mine'] == true,
      authorId: (author['id'] as num?)?.toInt(),
      authorName: author['name']?.toString() ?? '匿名用户',
      authorAvatar: (avatar == null || avatar.isEmpty) ? null : avatar,
      replies: (json['replies'] as List?)
              ?.whereType<Map>()
              .map((item) => Comment.fromJson(item.cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }

  Comment copyWith({bool? liked, int? likes, List<Comment>? replies}) {
    return Comment(
      id: id,
      content: content,
      createdAt: createdAt,
      likes: likes ?? this.likes,
      liked: liked ?? this.liked,
      mine: mine,
      authorId: authorId,
      authorName: authorName,
      authorAvatar: authorAvatar,
      replies: replies ?? this.replies,
    );
  }
}

class CommentsResult {
  const CommentsResult({
    required this.items,
    required this.total,
    required this.page,
    required this.totalPages,
  });

  final List<Comment> items;
  final int total;
  final int page;
  final int totalPages;

  bool get hasMore => page < totalPages;

  factory CommentsResult.fromJson(Map<String, dynamic> json) {
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {};

    return CommentsResult(
      items: ((json['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((item) => Comment.fromJson(item.cast<String, dynamic>()))
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (meta['page'] as num?)?.toInt() ?? 1,
      totalPages: (meta['total_pages'] as num?)?.toInt() ?? 1,
    );
  }
}
