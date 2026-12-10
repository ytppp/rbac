import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../widgets/app_image.dart';

/// 写游记 / 编辑内容。
///
/// 移动端的发布链路完全原生，不跳后台 Web 编辑器：
///   选封面 → 上传（POST /admin/note_images）→ 填标题 / 频道 / 正文
///   → 保存草稿（POST /admin/notes）→ 提交审核（POST /admin/notes/:id/submit）
///
/// [draft] 为空是新建；不为空是继续编辑（草稿 / 被驳回 / 已发布均可）。
class PublishEditorPage extends StatefulWidget {
  const PublishEditorPage({super.key, this.draft});

  final Note? draft;

  @override
  State<PublishEditorPage> createState() => _PublishEditorPageState();
}

class _PublishEditorPageState extends State<PublishEditorPage> {
  final _title = TextEditingController();
  final _content = TextEditingController();
  final _tags = TextEditingController();
  final _picker = ImagePicker();

  List<ChannelInfo> _channels = const [];
  String? _channel;

  String? _coverUrl;
  double _coverRatio = 0.75;

  bool _uploading = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.draft != null;

  @override
  void initState() {
    super.initState();

    final draft = widget.draft;
    if (draft != null) {
      _title.text = draft.title;
      _content.text = draft.content ?? '';
      _tags.text = draft.tags.join('、');
      _coverUrl = draft.cover.isEmpty ? null : draft.cover;
      _coverRatio = draft.coverRatio <= 0 ? 0.75 : draft.coverRatio;
      _channel = draft.channel.isEmpty ? null : draft.channel;
    }

    _loadChannels();
  }

  Future<void> _loadChannels() async {
    // 需要读 AppScope（InheritedWidget），放到首帧之后再取
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    try {
      final channels = await AppScope.of(context).notes.channels();

      if (!mounted) return;
      setState(() {
        _channels = channels.where((channel) => channel.name != '推荐').toList();
        _channel ??= _channels.isEmpty ? null : _channels.first.name;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _pickCover() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 88,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final url = await AppScope.of(context).publish.uploadCover(picked.path);

      if (!mounted) return;
      setState(() {
        _coverUrl = url;
        _uploading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = error.toString();
      });
    }
  }

  List<String> get _tagList => _tags.text
      .split(RegExp(r'[,，、\s]+'))
      .map((tag) => tag.trim().replaceAll('#', ''))
      .where((tag) => tag.isNotEmpty)
      .take(5)
      .toList();

  String? _validate() {
    if (_coverUrl == null) return '请先选择一张封面图';
    if (_title.text.trim().isEmpty) return '给这篇游记起个标题吧';
    if (_title.text.trim().length > 100) return '标题最多 100 个字';
    if (_channel == null) return '请选择频道';
    if (_content.text.trim().length < 10) return '正文至少写 10 个字';
    return null;
  }

  Future<void> _save({required bool submit}) async {
    final message = _validate();
    if (message != null) {
      showToast(context, message);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final api = AppScope.of(context).publish;

      final note = _isEdit
          ? await api.update(
              id: widget.draft!.id,
              title: _title.text,
              channel: _channel!,
              content: _content.text,
              coverUrl: _coverUrl!,
              coverRatio: _coverRatio,
              tags: _tagList,
            )
          : await api.createDraft(
              title: _title.text,
              channel: _channel!,
              content: _content.text,
              coverUrl: _coverUrl!,
              coverRatio: _coverRatio,
              tags: _tagList,
            );

      if (submit) {
        await api.submit(note.id);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
      showToast(context, error.message);
    }
  }

  Future<void> _deleteDraft() async {
    final draft = widget.draft;
    if (draft == null) return;

    final ok = await confirmDialog(
      context,
      title: '删除这篇内容？',
      message: '删除后不可恢复。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok || !mounted) return;

    try {
      await AppScope.of(context).publish.deleteDraft(draft.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _tags.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? '编辑内容' : '写游记'),
        actions: [
          if (draft != null && draft.status == 'draft')
            IconButton(
              onPressed: _saving ? null : _deleteDraft,
              icon: const Icon(Icons.delete_outline, size: 20),
              color: AppColors.ink2,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (draft != null && draft.status != 'draft') _buildStatusHint(draft),
          _buildCover(),
          const SizedBox(height: 18),
          _buildTitleField(),
          const SizedBox(height: 14),
          _buildChannelField(),
          const SizedBox(height: 14),
          _buildContentField(),
          const SizedBox(height: 14),
          _buildTagsField(),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFC0392B), height: 1.5),
            ),
          ],
          const SizedBox(height: 20),
          _buildTips(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.line, width: 0.8)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _save(submit: false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('保存草稿', style: TextStyle(fontSize: 14.5)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _saving ? null : () => _save(submit: true),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('提交审核'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusHint(Note draft) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 15, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '当前状态：${draft.statusText}。保存后需要重新提交审核，审核通过才会出现在首页。',
              style: const TextStyle(fontSize: 11.5, color: AppColors.ink2, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover() {
    return GestureDetector(
      onTap: _uploading ? null : _pickCover,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line, width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_coverUrl != null)
                AppImage(url: _coverUrl!, fit: BoxFit.cover)
              else
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.add_photo_alternate_outlined, size: 28, color: AppColors.ink3),
                    SizedBox(height: 8),
                    Text(
                      '添加封面图',
                      style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '建议 4:3 竖图，不超过 5MB',
                      style: TextStyle(fontSize: 10.5, color: AppColors.ink3),
                    ),
                  ],
                ),
              if (_uploading)
                Container(
                  color: Colors.black.withValues(alpha: 0.35),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 10),
                        Text(
                          '封面上传中…',
                          style: TextStyle(fontSize: 12, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_coverUrl != null && !_uploading)
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '更换封面',
                      style: TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return TextField(
      controller: _title,
      maxLength: 100,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink1),
      decoration: const InputDecoration(
        hintText: '标题：一句话说出这次旅行',
        counterText: '',
      ),
    );
  }

  Widget _buildChannelField() {
    if (_channels.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          '频道加载中…',
          style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _channel,
          isExpanded: true,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(Icons.expand_more, size: 18, color: AppColors.ink3),
          style: const TextStyle(fontSize: 13.5, color: AppColors.ink1),
          hint: const Text('选择频道', style: TextStyle(fontSize: 13.5, color: AppColors.ink3)),
          items: _channels
              .map(
                (channel) => DropdownMenuItem(
                  value: channel.name,
                  child: Text(
                    channel.icon.isEmpty ? channel.name : '${channel.icon}  ${channel.name}',
                  ),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _channel = value),
        ),
      ),
    );
  }

  Widget _buildContentField() {
    return TextField(
      controller: _content,
      minLines: 8,
      maxLines: null,
      style: const TextStyle(fontSize: 14, height: 1.8, color: AppColors.ink1),
      decoration: const InputDecoration(
        hintText: '正文：路线怎么走、花了多少钱、哪一刻最难忘……\n\n支持简单 Markdown：# 小标题、**加粗**、- 列表',
        hintStyle: TextStyle(fontSize: 13, height: 1.7, color: AppColors.ink3),
      ),
    );
  }

  Widget _buildTagsField() {
    return TextField(
      controller: _tags,
      style: const TextStyle(fontSize: 13, color: AppColors.ink1),
      decoration: const InputDecoration(
        hintText: '标签（可选）：用顿号或空格分隔，最多 5 个',
        hintStyle: TextStyle(fontSize: 12.5, color: AppColors.ink3),
        prefixIcon: Icon(Icons.tag, size: 17, color: AppColors.ink3),
        prefixIconConstraints: BoxConstraints(minWidth: 38),
      ),
    );
  }

  Widget _buildTips() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified_outlined, size: 15, color: AppColors.ink3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '提交后进入人工审核，通常 24 小时内处理。审核通过会出现在首页与对应频道；'
              '被驳回时可以在「我的内容」里看到原因并修改重投。',
              style: TextStyle(fontSize: 11.5, color: AppColors.ink3, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}
