import 'package:flutter/material.dart';

import '../core/api_config.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../state/app_scope.dart';
import '../widgets/avatar_bubble.dart';
import 'login_page.dart';
import 'my_collection_page.dart';
import 'my_content_page.dart';
import 'profile_edit_page.dart';
import 'security_page.dart';

/// 我的：登录态、内容入口、账号安全、退出登录。
class MinePage extends StatefulWidget {
  const MinePage({super.key});

  @override
  State<MinePage> createState() => _MinePageState();
}

class _MinePageState extends State<MinePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<void> _openLogin({bool register = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LoginPage(startWithRegister: register)),
    );
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: '退出登录？',
      message: '退出后会清理本机登录凭证，其他设备不受影响。',
      confirmText: '退出',
    );
    if (!ok || !mounted) return;

    await AppScope.of(context).auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scope = AppScope.of(context);

    return ListenableBuilder(
      listenable: scope.auth,
      builder: (context, _) {
        final auth = scope.auth;
        final user = auth.user;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
            children: [
              user == null
                  ? _buildGuestCard()
                  : _buildUserCard(user.name, user.email, user.avatarUrl),
              const SizedBox(height: 16),
              _buildGroup([
                _MenuRow(
                  icon: Icons.edit_note,
                  label: '我的内容',
                  hint: '草稿 / 审核进度 / 已发布',
                  onTap: () async {
                    if (!await ensureLoggedIn(context)) return;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyContentPage()),
                    );
                  },
                ),
                _MenuRow(
                  icon: Icons.bookmark_border,
                  label: '我的收藏',
                  onTap: () async {
                    if (!await ensureLoggedIn(context)) return;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const MyCollectionPage(type: CollectionType.favorites),
                      ),
                    );
                  },
                ),
                _MenuRow(
                  icon: Icons.favorite_border,
                  label: '我点赞的',
                  onTap: () async {
                    if (!await ensureLoggedIn(context)) return;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const MyCollectionPage(type: CollectionType.likes),
                      ),
                    );
                  },
                ),
              ]),
              const SizedBox(height: 14),
              _buildGroup([
                _MenuRow(
                  icon: Icons.person_outline,
                  label: '编辑资料',
                  onTap: () async {
                    if (!await ensureLoggedIn(context)) return;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileEditPage()),
                    );
                  },
                ),
                _MenuRow(
                  icon: Icons.shield_outlined,
                  label: '账号安全',
                  hint: '登录设备 / 安全记录',
                  onTap: () async {
                    if (!await ensureLoggedIn(context)) return;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SecurityPage()),
                    );
                  },
                ),
              ]),
              const SizedBox(height: 14),
              _buildGroup([
                _MenuRow(
                  icon: Icons.info_outline,
                  label: '关于行迹',
                  hint: 'v1.0.0',
                  onTap: () => _showAbout(),
                ),
              ]),
              if (user != null) ...[
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _logout,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      foregroundColor: AppColors.accent,
                      side: BorderSide(color: AppColors.accent.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('退出登录', style: TextStyle(fontSize: 14)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserCard(String name, String email, String? avatarUrl) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppGradients.brand,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x330E7C86), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: AvatarBubble(
              name: name,
              avatarUrl: avatarUrl,
              colorHex: '#0E7C86',
              size: 52,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? '行迹用户' : name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xCCFFFFFF)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: const Text(
              '旅程记录者',
              style: TextStyle(fontSize: 10.5, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrandMark(size: 38),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    '登录行迹',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink1,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    '同步收藏、点赞与你的游记',
                    style: TextStyle(fontSize: 11.5, color: AppColors.ink3),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _openLogin(),
                  child: const Text('登录'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _openLogin(register: true),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('注册'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.only(left: 50),
                child: Divider(height: 0.8),
              ),
            children[i],
          ],
        ],
      ),
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('关于行迹', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '行迹 · Tracemark\n用地图串起行程，用照片收藏沿途风景。',
              style: TextStyle(fontSize: 13, height: 1.7, color: AppColors.ink2),
            ),
            const SizedBox(height: 12),
            Text(
              '接口：${ApiConfig.baseUrl}',
              style: const TextStyle(fontSize: 11, color: AppColors.ink3),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('好'),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.ink2),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(fontSize: 14, color: AppColors.ink1),
            ),
            const Spacer(),
            if (hint != null)
              Text(
                hint!,
                style: const TextStyle(fontSize: 11.5, color: AppColors.ink3),
              ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, size: 17, color: AppColors.ink3),
          ],
        ),
      ),
    );
  }
}
