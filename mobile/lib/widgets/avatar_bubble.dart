import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import 'app_image.dart';

/// 头像：有图用图，没图用「昵称首字 + 品牌色块」，
/// 与社区端一致（avatar_color 由后端给）。
class AvatarBubble extends StatelessWidget {
  const AvatarBubble({
    super.key,
    required this.name,
    this.avatarUrl,
    this.colorHex,
    this.size = 36,
  });

  final String name;
  final String? avatarUrl;
  final String? colorHex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(colorHex);

    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      return ClipOval(
        child: AppImage(
          url: avatarUrl!,
          width: size,
          height: size,
          radius: size / 2,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.18)!],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initialOf(name),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 品牌标识：渐变小方块 + 「迹」字
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppGradients.brand,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: const [
          BoxShadow(color: Color(0x330E7C86), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '迹',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.52,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
