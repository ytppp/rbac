import 'package:flutter/material.dart';

import '../models/note.dart';
import 'note_card.dart';

/// 两列瀑布流。
///
/// 不引第三方瀑布流依赖，直接按「封面比例估算高度，塞进较矮的一列」的方式排布：
///   - 卡片高度 = 列宽 / cover_ratio + 文字区固定高度
///   - 图片在加载前就按比例占位，滚动时不会跳动
/// 数据量是分页拉取的（20 条/页），一次性构建两张 Column 的开销可以接受。
class MasonryGrid extends StatelessWidget {
  const MasonryGrid({
    super.key,
    required this.notes,
    required this.onTap,
    required this.onLike,
    this.spacing = 10,
  });

  final List<Note> notes;
  final void Function(Note note) onTap;
  final void Function(Note note) onLike;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth - spacing) / 2;
        final left = <Note>[];
        final right = <Note>[];
        var leftHeight = 0.0;
        var rightHeight = 0.0;

        for (final note in notes) {
          final ratio = note.coverRatio <= 0 ? 0.75 : note.coverRatio.clamp(0.4, 2.4);
          final height = columnWidth / ratio + 86;

          if (leftHeight <= rightHeight) {
            left.add(note);
            leftHeight += height + spacing;
          } else {
            right.add(note);
            rightHeight += height + spacing;
          }
        }

        Widget column(List<Note> items) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final note in items) ...[
                NoteCard(
                  note: note,
                  width: columnWidth,
                  onTap: () => onTap(note),
                  onLike: () => onLike(note),
                ),
                SizedBox(height: spacing),
              ],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: column(left)),
            SizedBox(width: spacing),
            Expanded(child: column(right)),
          ],
        );
      },
    );
  }
}
