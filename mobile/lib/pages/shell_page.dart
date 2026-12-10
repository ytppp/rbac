import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';
import '../state/app_scope.dart';
import 'discover_page.dart';
import 'home_page.dart';
import 'mine_page.dart';
import 'notifications_page.dart';
import 'publish_editor_page.dart';

/// 主框架：四个 tab + 中间的发布入口。
///
/// 发布不做成 tab 而是「抬起的圆形按钮」：
/// 它是动作而不是目的地，点开是独立页面，保存后回到原来的 tab，
/// 不会把编辑到一半的内容丢在后台 tab 里。
class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;

  static const _pages = <Widget>[
    HomePage(),
    DiscoverPage(),
    NotificationsPage(),
    MinePage(),
  ];

  Future<void> _openEditor() async {
    if (!await ensureLoggedIn(context)) return;
    if (!mounted) return;

    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PublishEditorPage()),
    );

    if (published == true && mounted) {
      // 发布成功后停在「我的」，方便看到刚提交的内容状态
      setState(() => _index = 3);
      showToast(context, '已提交审核，可在「我的内容」里查看进度');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);

    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.line, width: 0.8)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                _NavItem(
                  icon: Icons.auto_stories_outlined,
                  activeIcon: Icons.auto_stories,
                  label: '首页',
                  active: _index == 0,
                  onTap: () => setState(() => _index = 0),
                ),
                _NavItem(
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore,
                  label: '发现',
                  active: _index == 1,
                  onTap: () => setState(() => _index = 1),
                ),
                _PublishButton(onTap: _openEditor),
                AnimatedBuilder(
                  animation: scope.unread,
                  builder: (context, _) => _NavItem(
                    icon: Icons.notifications_none,
                    activeIcon: Icons.notifications,
                    label: '消息',
                    active: _index == 2,
                    badge: scope.unread.value,
                    onTap: () => setState(() => _index = 2),
                  ),
                ),
                _NavItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: '我的',
                  active: _index == 3,
                  onTap: () => setState(() => _index = 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.ink3;

    return Expanded(
      child: InkResponse(
        onTap: onTap,
        radius: 30,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(active ? activeIcon : icon, size: 23, color: color),
                if (badge > 0)
                  Positioned(
                    right: -7,
                    top: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      constraints: const BoxConstraints(minWidth: 15),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: color,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 中间的发布按钮：品牌渐变圆形 + 加号
class _PublishButton extends StatelessWidget {
  const _PublishButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 46,
            height: 34,
            decoration: BoxDecoration(
              gradient: AppGradients.brand,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3D0E7C86),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.add, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
