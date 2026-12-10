import 'package:flutter/material.dart';

import 'theme.dart';

/// 点赞数格式化：与社区端一致，超过 1 万折算成 `1.2万`。
String formatCount(int value) {
  if (value >= 100000000) {
    final unit = value / 100000000;
    return '${_trim(unit)}亿';
  }
  if (value >= 10000) {
    final unit = value / 10000;
    return '${_trim(unit)}万';
  }
  return '$value';
}

String _trim(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

/// 相对时间：列表里展示「3 分钟前」，超过 30 天直接给日期
String timeAgo(String? iso, {DateTime? now}) {
  final time = _parse(iso);
  if (time == null) return '';

  final current = now ?? DateTime.now();
  final diff = current.difference(time);

  if (diff.isNegative) return '刚刚';
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
  if (diff.inHours < 24) return '${diff.inHours} 小时前';
  if (diff.inDays < 30) return '${diff.inDays} 天前';

  return '${time.year}-${_pad(time.month)}-${_pad(time.day)}';
}

String formatDateTime(String? iso) {
  final time = _parse(iso);
  if (time == null) return '';
  return '${time.year}-${_pad(time.month)}-${_pad(time.day)} '
      '${_pad(time.hour)}:${_pad(time.minute)}';
}

/// 头像色块里的首字：中文取第一个字，英文取首字母大写
String initialOf(String? name) {
  final text = (name ?? '').trim();
  if (text.isEmpty) return '?';
  return text.substring(0, 1).toUpperCase();
}

/// `#RRGGBB` → Color，解析失败时回退到品牌青
Color colorFromHex(String? hex, {Color fallback = AppColors.primary}) {
  final value = (hex ?? '').replaceFirst('#', '');
  if (value.length != 6) return fallback;

  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return fallback;

  return Color(0xFF000000 | parsed);
}

DateTime? _parse(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.toLocal();
}

String _pad(int value) => value.toString().padLeft(2, '0');
