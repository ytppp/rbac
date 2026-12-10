import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/note.dart';
import '../state/app_scope.dart';
import '../widgets/note_tile.dart';
import '../widgets/page_status.dart';
import 'note_detail_page.dart';
import 'publish_editor_page.dart';

/// 我的内容：草稿 / 待审 / 已发布 / 已驳回 / 已下架 全部状态，
/// 并按状态给出可执行动作（继续编辑、提交审核、撤回）。
class MyContentPage extends StatefulWidget {
  const MyContentPage({super.key});

  @override
  State<MyContentPage> createState() => _MyContentPageState();
}

class _MyContentPageState extends State<MyContentPage> {
  static const _filters = <String, String>{
    '': '全部',
    'draft': '草稿',
    'pending': '待审核',
    'published': '已发布',
    'rejected': '已驳回',
    'archived': '已下架',
  };

  final _scroll = ScrollController();
  List<Note> _notes = const [];
  String _status = '';
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final page = await AppScope.of(context).publish.myNotes(
            status: _status.isEmpty ? null : _status,
            page: 1,
          );

      if (!mounted) return;
      setState(() {
        _notes = page.items;
        _page = page.page;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;

    setState(() => _loadingMore = true);

    try {
      final page = await AppScope.of(context).publish.myNotes(
            status: _status.isEmpty ? null : _status,
            page: _page + 1,
          );

      if (!mounted) return;
      setState(() {
        _notes = [..._notes, ...page.items];
        _page = page.page;
        _hasMore = page.hasMore;
      });
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _switchStatus(String status) async {
    if (status == _status) return;
    setState(() => _status = status);
    await _load();
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PublishEditorPage()),
    );
    if (created == true) await _load();
  }

  Future<void> _edit(Note note) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PublishEditorPage(draft: note)),
    );
    if (saved == true) await _load();
  }

  Future<void> _submit(Note note) async {
    final publish = AppScope.of(context).publish;
    final ok = await confirmDialog(
      context,
      title: '提交审核？',
      message: '提交后进入人工审核，审核通过才会出现在首页。',
      confirmText: '提交',
    );
    if (!ok) return;

    try {
      await publish.submit(note.id);
      if (!mounted) return;
      showToast(context, '已提交审核');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  Future<void> _withdraw(Note note) async {
    final publish = AppScope.of(context).publish;
    final ok = await confirmDialog(
      context,
      title: '撤回待审内容？',
      message: '撤回后内容回到草稿，可以继续修改。',
      confirmText: '撤回',
    );
    if (!ok) return;

    try {
      await publish.withdraw(note.id);
      if (!mounted) return;
      showToast(context, '已撤回为草稿');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  Future<void> _openDetail(Note note) async {
    if (note.status != 'published') {
      await _edit(note);
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(noteId: note.id, preview: note),
      ),
    );
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的内容'),
        actions: [
          IconButton(
            onPressed: _create,
            icon: const Icon(Icons.add, size: 22, color: AppColors.primary),
            tooltip: '写新游记',
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final entry = _filters.entries.elementAt(index);
                final active = entry.key == _status;

                return GestureDetector(
                  onTap: () => _switchStatus(entry.key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : AppColors.card,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      border: Border.all(
                        color: active ? AppColors.primary : AppColors.line,
                        width: 0.8,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: active ? Colors.white : AppColors.ink2,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading) return const PageLoading();
    if (_error != null) return PageError(message: _error!, onRetry: _load);
    if (_notes.isEmpty) {
      return PageEmpty(
        text: _status.isEmpty ? '还没有发布过内容\n写下第一篇游记吧' : '这个状态下没有内容',
        icon: Icons.edit_note,
        action: FilledButton(
          onPressed: _create,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(140, 42),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('写游记'),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        itemCount: _notes.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index >= _notes.length) {
            return LoadMoreFooter(loading: _loadingMore, hasMore: _hasMore);
          }

          final note = _notes[index];
          return NoteTile(
            note: note,
            showStatus: true,
            onTap: () => _openDetail(note),
            footer: _buildActions(note),
          );
        },
      ),
    );
  }

  Widget _buildActions(Note note) {
    final actions = <Widget>[];

    if (note.status == 'draft' || note.status == 'rejected') {
      actions.add(_ActionLink(text: '继续编辑', onTap: () => _edit(note)));
      actions.add(_ActionLink(text: '提交审核', primary: true, onTap: () => _submit(note)));
    } else if (note.status == 'pending') {
      actions.add(_ActionLink(text: '撤回修改', onTap: () => _withdraw(note)));
      actions.add(_ActionLink(text: '查看进度', onTap: () => _edit(note)));
    } else if (note.status == 'published' || note.status == 'archived') {
      actions.add(_ActionLink(text: '编辑（需重新审核）', onTap: () => _edit(note)));
    }

    if (actions.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line, width: 0.8)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            actions[i],
          ],
        ],
      ),
    );
  }
}

class _ActionLink extends StatelessWidget {
  const _ActionLink({required this.text, required this.onTap, this.primary = false});

  final String text;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: primary ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            color: primary ? Colors.white : AppColors.ink2,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
