import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/note.dart';

/// 频道栏：横向滚动的胶囊标签，选中态用品牌青。
class ChannelBar extends StatelessWidget {
  const ChannelBar({
    super.key,
    required this.channels,
    required this.selected,
    required this.onSelect,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final List<ChannelInfo> channels;
  final String selected;
  final ValueChanged<String> onSelect;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: channels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final channel = channels[index];
          final active = channel.name == selected;

          return GestureDetector(
            onTap: () => onSelect(channel.name),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active ? AppColors.primary : AppColors.card,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(
                  color: active ? AppColors.primary : AppColors.line,
                  width: 0.8,
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (channel.icon.isNotEmpty) ...[
                    Text(channel.icon, style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    channel.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? Colors.white : AppColors.ink2,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
