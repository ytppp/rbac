import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../models/session.dart';
import '../state/app_scope.dart';
import '../widgets/page_status.dart';

/// 账号安全：登录设备管理 + 最近安全活动时间线。
///
/// 对应后端 `/profile/sessions`、`/profile/sessions/:id`、`/profile/security_events`。
/// 下线设备会让对应 token 立即失效，是账号异常时的第一处置动作。
class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  List<DeviceSession> _sessions = const [];
  List<SecurityEvent> _events = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = AppScope.of(context).profile;
      final sessions = await api.sessions();
      final events = await api.securityEvents(page: 1);

      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _events = events.items;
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

  Future<void> _revoke(DeviceSession session) async {
    final profile = AppScope.of(context).profile;
    final ok = await confirmDialog(
      context,
      title: '下线该设备？',
      message: '${session.deviceLabel} 需要重新登录才能继续使用。',
      confirmText: '下线',
      danger: true,
    );
    if (!ok) return;

    try {
      await profile.revokeSession(session.id);
      if (!mounted) return;
      showToast(context, '已下线该设备');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  Future<void> _revokeOthers() async {
    final profile = AppScope.of(context).profile;
    final ok = await confirmDialog(
      context,
      title: '下线其他所有设备？',
      message: '当前设备保持登录，其他设备需要重新登录。',
      confirmText: '全部下线',
      danger: true,
    );
    if (!ok) return;

    try {
      final count = await profile.revokeOthers();
      if (!mounted) return;
      showToast(context, '已下线 $count 个设备');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('账号安全')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const PageLoading();
    if (_error != null) return PageError(message: _error!, onRetry: _load);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          Row(
            children: [
              const Text(
                '登录设备',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink1,
                ),
              ),
              const Spacer(),
              if (_sessions.length > 1)
                TextButton(
                  onPressed: _revokeOthers,
                  child: const Text('下线其他设备', style: TextStyle(fontSize: 12.5)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                '暂无设备信息',
                style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line, width: 0.8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < _sessions.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.only(left: 14),
                        child: Divider(height: 0.8),
                      ),
                    _SessionRow(
                      session: _sessions[i],
                      onRevoke: _sessions[i].current ? null : () => _revoke(_sessions[i]),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 22),
          const Text(
            '最近安全活动',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.ink1,
            ),
          ),
          const SizedBox(height: 10),
          if (_events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                '暂无安全活动记录',
                style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line, width: 0.8),
              ),
              child: Column(
                children: [
                  for (final event in _events) _EventRow(event: event),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            '提示：修改密码、被管理员重置密码或封禁都会让已签发的登录凭证立即失效。',
            style: TextStyle(fontSize: 11, color: AppColors.ink3, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, this.onRevoke});

  final DeviceSession session;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            session.current ? Icons.smartphone : Icons.devices_other,
            size: 20,
            color: session.current ? AppColors.primary : AppColors.ink3,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      session.deviceLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink1,
                      ),
                    ),
                    if (session.current) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          '当前设备',
                          style: TextStyle(fontSize: 9.5, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${session.ip} · ${timeAgo(session.lastSeenAt)}活跃',
                  style: const TextStyle(fontSize: 11, color: AppColors.ink3),
                ),
              ],
            ),
          ),
          if (onRevoke != null)
            TextButton(
              onPressed: onRevoke,
              child: const Text(
                '下线',
                style: TextStyle(fontSize: 12, color: AppColors.accent),
              ),
            ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final SecurityEvent event;

  IconData get _icon {
    switch (event.action) {
      case 'login':
        return Icons.login;
      case 'password_change':
      case 'password_reset':
        return Icons.lock_reset;
      case 'email_change':
        return Icons.alternate_email;
      case 'passkey_add':
      case 'passkey_remove':
        return Icons.fingerprint;
      case 'otp_enable':
      case 'otp_disable':
      case 'otp_recovery':
        return Icons.shield_outlined;
      default:
        return Icons.history;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(_icon, size: 13, color: AppColors.ink2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.ink1,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if ((event.detail ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    event.detail!,
                    style: const TextStyle(fontSize: 11, color: AppColors.ink3, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            timeAgo(event.createdAt),
            style: const TextStyle(fontSize: 10.5, color: AppColors.ink3),
          ),
        ],
      ),
    );
  }
}
