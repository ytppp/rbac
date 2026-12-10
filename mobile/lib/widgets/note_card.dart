import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/note.dart';
import 'app_image.dart';
import 'avatar_bubble.dart';

/// 瀑布流卡片：封面（按 cover_ratio 占位）+ 两行标题 + 作者 + 点赞。
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.width,
    required this.onTap,
    required this.onLike,
  });

  final Note note;

  /// 由瀑布流算好的列宽，图片高度 = 宽度 / 封面比例
  final double width;
  final VoidCallback onTap;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final ratio = note.coverRatio <= 0 ? 0.75 : note.coverRatio.clamp(0.4, 2.4);

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                AppImage(
                  url: note.cover,
                  width: width,
                  height: width / ratio,
                  fit: BoxFit.cover,
                ),
                if (note.pinned || note.featured || note.recommended)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: _CornerBadge(
                      text: note.pinned
                          ? '置顶'
                          : note.featured
                              ? '精华'
                              : '推荐',
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      AvatarBubble(
                        name: note.author,
                        avatarUrl: note.authorAvatar,
                        colorHex: note.avatarColor,
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          note.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.ink3),
                        ),
                      ),
                      _LikeButton(
                        liked: note.liked,
                        count: note.likes,
                        onTap: onLike,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CornerBadge extends StatelessWidget {
  const _CornerBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10, color: Colors.white, height: 1.1),
      ),
    );
  }
}

/// 点赞按钮：未登录时由外层弹出登录提示
class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.liked, required this.count, required this.onTap});

  final bool liked;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              liked ? Icons.favorite : Icons.favorite_border,
              size: 13,
              color: liked ? AppColors.accent : AppColors.ink3,
            ),
            const SizedBox(width: 3),
            Text(
              formatCount(count),
              style: TextStyle(
                fontSize: 11,
                color: liked ? AppColors.accent : AppColors.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
