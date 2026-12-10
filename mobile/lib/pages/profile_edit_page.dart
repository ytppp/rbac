import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../state/app_scope.dart';

/// 编辑资料 + 修改密码。
///
/// 换邮箱是敏感操作：后端会发通知到旧邮箱并记录安全活动；
/// 改密码会让所有已登录设备下线，成功后需要重新登录。
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();

  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;

    final user = AppScope.of(context).auth.user;
    _name.text = user?.name ?? '';
    _email.text = user?.email ?? '';
    _initialized = true;
  }

  Future<void> _saveProfile() async {
    final name = _name.text.trim();
    final email = _email.text.trim();

    if (name.isEmpty) {
      showToast(context, '昵称不能为空');
      return;
    }
    if (!email.contains('@')) {
      showToast(context, '请填写正确的邮箱');
      return;
    }

    setState(() => _savingProfile = true);
    final scope = AppScope.of(context);

    try {
      final user = await scope.profile.updateProfile(
            name: name,
            email: email,
          );

      await scope.auth.applyUser(user);
      if (!mounted) return;
      showToast(context, '资料已更新');
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _savePassword() async {
    if (_current.text.isEmpty) {
      showToast(context, '请输入当前密码');
      return;
    }
    if (_password.text.length < 8) {
      showToast(context, '新密码至少 8 位');
      return;
    }
    if (_password.text != _confirm.text) {
      showToast(context, '两次输入的新密码不一致');
      return;
    }

    setState(() => _savingPassword = true);

    try {
      await AppScope.of(context).profile.changePassword(
            currentPassword: _current.text,
            password: _password.text,
            passwordConfirmation: _confirm.text,
          );

      if (!mounted) return;
      showToast(context, '密码已修改，请重新登录');

      await AppScope.of(context).auth.logout();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (error) {
      if (mounted) showToast(context, error.message);
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('编辑资料')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          _buildSection(
            title: '基本资料',
            children: [
              TextField(
                controller: _name,
                maxLength: 50,
                decoration: const InputDecoration(
                  labelText: '昵称',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: '登录邮箱'),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _savingProfile ? null : _saveProfile,
                child: _savingProfile
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('保存资料'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSection(
            title: '修改密码',
            children: [
              TextField(
                controller: _current,
                obscureText: true,
                decoration: const InputDecoration(labelText: '当前密码'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '新密码',
                  helperText: '至少 8 位，建议包含字母、数字与符号',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: true,
                decoration: const InputDecoration(labelText: '确认新密码'),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: _savingPassword ? null : _savePassword,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _savingPassword
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('修改密码'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.ink1,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
