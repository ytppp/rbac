/// 极简 Markdown 解析。
///
/// 社区端的正文是 Markdown（编辑器里写的），Flutter 端不做完整渲染，
/// 只把它拆成「段落 / 小标题 / 图片」三种块，交给原生 Text 与 Image 展示，
/// 避免引入体积较大的 markdown 渲染依赖，也保证长文滚动性能。
class MdBlock {
  const MdBlock({required this.text, this.heading = false, this.images = const []});

  final String text;
  final bool heading;
  final List<String> images;

  bool get isEmpty => text.trim().isEmpty && images.isEmpty;
}

final _imagePattern = RegExp(r'!\[[^\]]*\]\(([^)]+)\)');
final _linkPattern = RegExp(r'\[([^\]]*)\]\([^)]*\)');
final _headingPattern = RegExp(r'^(#{1,6})\s+(.*)$');
final _bulletPattern = RegExp(r'^\s*([-*+]|\d{1,2}\.)\s+');
final _rulePattern = RegExp(r'^\s*([-*_])\1{2,}\s*$');

List<MdBlock> markdownToBlocks(String? source) {
  if (source == null || source.trim().isEmpty) return const [];

  final lines = source.replaceAll('\r\n', '\n').split('\n');
  final blocks = <MdBlock>[];
  final buffer = StringBuffer();
  var images = <String>[];
  var inCode = false;

  void flush() {
    final text = buffer.toString().trim();
    if (text.isNotEmpty || images.isNotEmpty) {
      blocks.add(MdBlock(text: text, images: List<String>.from(images)));
    }
    buffer.clear();
    images = <String>[];
  }

  for (final raw in lines) {
    final line = raw.trimRight();

    // 代码块整体保留原文，不做语法高亮
    if (line.trimLeft().startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode) {
      buffer.writeln(line);
      continue;
    }

    if (line.trim().isEmpty) {
      flush();
      continue;
    }

    if (_rulePattern.hasMatch(line)) continue;

    // 图片单独成块，正文里提到它的位置也保留一个空行
    for (final match in _imagePattern.allMatches(line)) {
      images.add(match.group(1)!.trim());
    }

    final withoutImages = line.replaceAll(_imagePattern, '').trim();
    if (withoutImages.isEmpty) {
      flush();
      continue;
    }

    final heading = _headingPattern.firstMatch(withoutImages);
    if (heading != null) {
      flush();
      blocks.add(MdBlock(text: _stripInline(heading.group(2)!), heading: true));
      continue;
    }

    final bullet = _bulletPattern.firstMatch(withoutImages);
    if (bullet != null) {
      flush();
      final text = _stripInline(withoutImages.substring(bullet.end));
      if (text.isNotEmpty) blocks.add(MdBlock(text: '· $text'));
      continue;
    }

    final quoteLine = withoutImages.startsWith('>')
        ? withoutImages.replaceFirst(RegExp(r'^>\s?'), '')
        : withoutImages;

    if (buffer.isNotEmpty) buffer.write('\n');
    buffer.write(_stripInline(quoteLine));
  }

  flush();
  blocks.removeWhere((block) => block.isEmpty);
  return blocks;
}

/// 去掉行内标记：粗体 / 斜体 / 行内代码 / 链接 / HTML 标签
String _stripInline(String text) {
  return text
      .replaceAllMapped(_linkPattern, (m) => m.group(1) ?? '')
      .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => m.group(1)!)
      .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => m.group(1)!)
      .replaceAllMapped(RegExp(r'(?<!\*)\*([^*]+)\*(?!\*)'), (m) => m.group(1)!)
      .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1)!)
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .trim();
}

/// 只取纯文本（搜索预览 / 分享文案）
String plainText(String? source, {int maxLength = 120}) {
  final blocks = markdownToBlocks(source);
  final text = blocks.map((block) => block.text).join(' ').replaceAll('\n', ' ').trim();
  if (text.length <= maxLength) return text;
  return '${text.substring(0, maxLength)}…';
}
