import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme.dart';
import 'pages/shell_page.dart';
import 'state/app_scope.dart';
import 'state/auth_controller.dart';

/// 应用根组件。
///
/// 主题与配色对齐社区端（app/）的旅行手账风格；
/// 只在浅色模式下调过色，深色模式留作后续版本。
class TracemarkApp extends StatefulWidget {
  const TracemarkApp({super.key});

  @override
  State<TracemarkApp> createState() => _TracemarkAppState();
}

class _TracemarkAppState extends State<TracemarkApp> {
  int? _badgeUserId;
  AuthController? _auth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBadge());
  }

  /// 冷启动就登录着的话，顺手把消息未读数拉回来，底部角标不用等进消息 tab
  Future<void> _initBadge() async {
    if (!mounted) return;

    final auth = AppScope.of(context).auth;
    _auth = auth;
    auth.addListener(_syncBadge);
    await _syncBadge();
  }

  /// 登录态变化时同步角标：退出登录清零，登录后拉一次未读数。
  /// 用 `_badgeUserId` 去重，避免 AuthController 频繁通知时重复请求。
  Future<void> _syncBadge() async {
    if (!mounted) return;
    final scope = AppScope.of(context);

    final userId = scope.auth.user?.id;
    if (userId == null) {
      _badgeUserId = null;
      scope.unread.value = 0;
      return;
    }

    if (userId == _badgeUserId && scope.unread.value > 0) return;
    _badgeUserId = userId;

    try {
      final result = await scope.notifications.list(page: 1);
      scope.unread.value = result.unread;
    } catch (_) {
      // 静默：角标拉不到不影响使用
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_syncBadge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '行迹',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const ShellPage(),
    );
  }
}
