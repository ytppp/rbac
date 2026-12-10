import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../pages/login_page.dart';
import '../state/app_scope.dart';

/// 轻提示：统一成浮动 SnackBar，避免各页面样式不一致。
void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 13, height: 1.4)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink1,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
}

/// 通用确认弹窗
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmText = '确定',
  String cancelText = '取消',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      content: message == null
          ? null
          : Text(
              message,
              style: const TextStyle(fontSize: 13.5, height: 1.6, color: AppColors.ink2),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelText, style: const TextStyle(color: AppColors.ink3)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            confirmText,
            style: TextStyle(color: danger ? AppColors.accent : AppColors.primary),
          ),
        ),
      ],
    ),
  );

  return result ?? false;
}

/// 需要登录的操作前调用：未登录时提示并可一键跳登录页。
///
/// 返回 true 表示当前已登录，调用方可以继续。
Future<bool> ensureLoggedIn(BuildContext context) async {
  final auth = AppScope.of(context).auth;
  if (auth.isLoggedIn) return true;

  final go = await confirmDialog(
    context,
    title: '登录后继续',
    message: '点赞、收藏、评论和发布都需要先登录，用社区账号即可。',
    confirmText: '去登录',
  );

  if (go && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(builder: (_) => const LoginPage()),
    );
  }

  return auth.isLoggedIn;
}
