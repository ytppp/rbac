/// 站内通知。
///
/// `action` 取值（见后端 Notification::ACTIONS）：
///   comment / like / review / report / warn / follow / system
/// 只有 comment / like / review 能点进内容详情，report / warn 只标已读。
class AppNotification {
  const AppNotification({
    required this.id,
    required this.action,
    required this.title,
    required this.body,
    required this.read,
    this.createdAt,
    this.actorName,
    this.actorAvatar,
    this.noteId,
    this.noteTitle,
  });

  final int id;
  final String action;
  final String title;
  final String body;
  final bool read;
  final String? createdAt;
  final String? actorName;
  final String? actorAvatar;
  final int? noteId;
  final String? noteTitle;

  bool get canOpenNote =>
      noteId != null && const ['comment', 'like', 'review'].contains(action);

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final actor = (json['actor'] as Map?)?.cast<String, dynamic>();
    final note = (json['note'] as Map?)?.cast<String, dynamic>();
    final avatar = actor?['avatar_url']?.toString();

    return AppNotification(
      id: (json['id'] as num?)?.toInt() ?? 0,
      action: json['action']?.toString() ?? 'system',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      read: json['read'] == true,
      createdAt: json['created_at']?.toString(),
      actorName: actor?['name']?.toString(),
      actorAvatar: (avatar == null || avatar.isEmpty) ? null : avatar,
      noteId: (note?['id'] as num?)?.toInt(),
      noteTitle: note?['title']?.toString(),
    );
  }

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      action: action,
      title: title,
      body: body,
      read: read ?? this.read,
      createdAt: createdAt,
      actorName: actorName,
      actorAvatar: actorAvatar,
      noteId: noteId,
      noteTitle: noteTitle,
    );
  }
}
