import 'package:flutter_test/flutter_test.dart';
import 'package:tracemark_app/core/formatters.dart';
import 'package:tracemark_app/core/markdown.dart';

/// 纯逻辑单测：格式化与正文解析，不依赖网络与 Widget。
///
/// 运行：`flutter test`
void main() {
  group('formatCount', () {
    test('一万以下原样输出', () {
      expect(formatCount(0), '0');
      expect(formatCount(9999), '9999');
    });

    test('超过一万折算成万', () {
      expect(formatCount(10000), '1万');
      expect(formatCount(12000), '1.2万');
      expect(formatCount(123456), '12.3万');
    });

    test('超过一亿折算成亿', () {
      expect(formatCount(100000000), '1亿');
      expect(formatCount(123000000), '1.2亿');
    });
  });

  group('timeAgo', () {
    final now = DateTime(2026, 12, 10, 15, 0);

    test('刚刚', () {
      expect(timeAgo(now.subtract(const Duration(seconds: 30)).toIso8601String(), now: now), '刚刚');
      expect(timeAgo(now.add(const Duration(minutes: 5)).toIso8601String(), now: now), '刚刚');
    });

    test('分钟 / 小时 / 天', () {
      expect(timeAgo(now.subtract(const Duration(minutes: 3)).toIso8601String(), now: now), '3 分钟前');
      expect(timeAgo(now.subtract(const Duration(hours: 5)).toIso8601String(), now: now), '5 小时前');
      expect(timeAgo(now.subtract(const Duration(days: 6)).toIso8601String(), now: now), '6 天前');
    });

    test('超过 30 天给日期', () {
      expect(timeAgo(now.subtract(const Duration(days: 40)).toIso8601String(), now: now), '2026-10-31');
    });

    test('空值与非法值返回空串', () {
      expect(timeAgo(null), '');
      expect(timeAgo('not-a-date'), '');
    });
  });

  group('initialOf', () {
    test('中文取首字', () => expect(initialOf('行迹'), '行'));
    test('英文首字母大写', () => expect(initialOf('tracemark'), 'T'));
    test('空值给问号', () => expect(initialOf('  '), '?'));
  });

  group('markdownToBlocks', () {
    test('空内容返回空列表', () {
      expect(markdownToBlocks(null), isEmpty);
      expect(markdownToBlocks('   '), isEmpty);
    });

    test('标题被识别为 heading', () {
      final blocks = markdownToBlocks('# 第一天\n我们从大理出发');
      expect(blocks.first.heading, isTrue);
      expect(blocks.first.text, '第一天');
      expect(blocks.any((b) => !b.heading && b.text.contains('大理')), isTrue);
    });

    test('图片抽出到 images，正文保留其它内容', () {
      final blocks = markdownToBlocks('洱海边\n\n![海](https://example.com/a.jpg)');
      final withImage = blocks.firstWhere((b) => b.images.isNotEmpty);
      expect(withImage.images.single, 'https://example.com/a.jpg');
    });

    test('链接只保留文字', () {
      final blocks = markdownToBlocks('参考[马蜂窝](https://mfw.cn)的路线');
      expect(blocks.single.text, '参考马蜂窝的路线');
    });
  });
}
