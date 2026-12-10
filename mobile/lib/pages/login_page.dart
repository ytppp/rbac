import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';
import '../state/app_scope.dart';
import '../widgets/avatar_bubble.dart';

/// 登录 / 注册（同一个页面切换模式）。
///
/// 走的是社区端同一套账号：POST /auth/login、POST /auth/register，
/// 登录成功后直接回到上一页，不需要再点一次。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.startWithRegister = false});

  final bool startWithRegister;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _confirm = TextEditingController();

  late bool _register = widget.startWithRegister;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);

    final email = _email.text.trim();
    final password = _password.text;
    final name = _name.text.trim();
    final confirm = _confirm.text;

    if (!email.contains('@')) {
      setState(() => _error = '请填写正确的邮箱');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = '密码至少 8 位');
      return;
    }
    if (_register) {
      if (name.isEmpty) {
        setState(() => _error = '请填写昵称');
        return;
      }
      if (password != confirm) {
        setState(() => _error = '两次输入的密码不一致');
        return;
      }
    }

    final auth = AppScope.of(context).auth;
    final ok = _register
        ? await auth.register(
            name: name,
            email: email,
            password: password,
            passwordConfirmation: confirm,
          )
        : await auth.login(email: email, password: password);

    if (!mounted) return;

    if (ok) {
      final scope = AppScope.of(context);

      // 登录成功后同步一次未读数，让底部「消息」角标准确
      try {
        final result = await scope.notifications.list();
        scope.unread.value = result.unread;
      } catch (_) {
        // 角标失败不影响登录
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = auth.error ?? '操作失败，请重试');
    }
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text.trim());

    final email = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('找回密码', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '填写注册邮箱，我们会发送重置链接（链接 30 分钟内有效）。',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.ink2),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'you@example.com'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消', style: TextStyle(color: AppColors.ink3)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('发送'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (email == null || email.isEmpty || !mounted) return;

    try {
      await AppScope.of(context).authApi.forgotPassword(email);
      if (mounted) showToast(context, '如果该邮箱已注册，重置邮件已发送');
    } catch (_) {
      if (mounted) showToast(context, '发送失败，请稍后再试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close, size: 20),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            const BrandMark(size: 46),
            const SizedBox(height: 18),
            Text(
              _register ? '创建账号' : '欢迎回来',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.ink1,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _register ? '注册后即可发布游记、收藏与评论' : '登录后同步你的收藏、点赞和游记',
              style: const TextStyle(fontSize: 12.5, color: AppColors.ink3, height: 1.6),
            ),
            const SizedBox(height: 26),
            if (_register) ...[
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: '昵称'),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
              decoration: const InputDecoration(hintText: '邮箱'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _obscure,
              textInputAction: _register ? TextInputAction.next : TextInputAction.done,
              onSubmitted: (_) => _register ? null : _submit(),
              decoration: InputDecoration(
                hintText: _register ? '密码（至少 8 位，含字母和数字）' : '密码',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    size: 18,
                    color: AppColors.ink3,
                  ),
                ),
              ),
            ),
            if (_register) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: '确认密码'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, size: 14, color: Color(0xFFC0392B)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFC0392B),
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: auth.busy ? null : _submit,
              child: auth.busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(_register ? '注册并登录' : '登录'),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _register = !_register;
                    _error = null;
                  }),
                  child: Text(
                    _register ? '已有账号？去登录' : '没有账号？立即注册',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                if (!_register)
                  TextButton(
                    onPressed: _forgotPassword,
                    child: const Text(
                      '忘记密码',
                      style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '演示账号：admin@example.com / Admin@123456\n'
                '（开发环境种子数据，正式环境请勿使用）',
                style: TextStyle(fontSize: 10.5, color: AppColors.ink3, height: 1.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
