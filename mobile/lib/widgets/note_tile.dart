import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/note.dart';
import 'app_image.dart';
import 'avatar_bubble.dart';

/// 单列列表项：横向卡片（封面左、文字右），用于「我的内容 / 收藏 / 作者主页」。
class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.note,
    required this.onTap,
    this.showStatus = false,
    this.trailing,
    this.footer,
  });

  final Note note;
  final VoidCallback onTap;

  /// 我的内容列表里展示「草稿 / 待审 / 已发布」
  final bool showStatus;
  final Widget? trailing;

  /// 卡片底部附加区（例如草稿的「提交审核 / 撤回」按钮）
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppImage(
                    url: note.cover,
                    width: 104,
                    height: 78,
                    radius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 78,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink1,
                            ),
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              if (showStatus) ...[
                                StatusChip(status: note.status, text: note.statusText),
                                const SizedBox(width: 8),
                              ],
                              AvatarBubble(
                                name: note.author,
                                avatarUrl: note.authorAvatar,
                                colorHex: note.avatarColor,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${note.channel} · ${timeAgo(note.updatedAt ?? note.scheduledAt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.ink3,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.favorite_border,
                                size: 13,
                                color: AppColors.ink3,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                formatCount(note.likes),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.ink3,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            if (footer != null) footer!,
          ],
        ),
      ),
    );
  }
}

/// 内容状态标签：草稿灰、待审琥珀、已发布青、驳回/下架珊瑚
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.text});

  final String status;
  final String text;

  Color get _color {
    switch (status) {
      case 'published':
        return AppColors.primary;
      case 'pending':
        return const Color(0xFFC88A1E);
      case 'rejected':
      case 'archived':
        return AppColors.accent;
      case 'scheduled':
        return const Color(0xFF6A62B8);
      default:
        return AppColors.ink3;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, height: 1.2, color: _color, fontWeight: FontWeight.w500),
      ),
    );
  }
}
