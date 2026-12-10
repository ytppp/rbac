import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../core/token_store.dart';
import '../data/auth_api.dart';
import '../data/comments_api.dart';
import '../data/me_api.dart';
import '../data/notes_api.dart';
import '../data/notifications_api.dart';
import '../data/profile_api.dart';
import '../data/publish_api.dart';
import 'auth_controller.dart';

/// 全局依赖容器。
///
/// 用 InheritedWidget 暴露「一次构造、整棵树共享」的服务实例：
/// 页面里 `AppScope.of(context).notes.feed(...)` 即可，无需每个页面 new 一遍。
/// 登录态变化通过 ListenableBuilder 订阅 [AuthController]，这个容器本身不变。
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.tokens,
    required this.auth,
    required this.unread,
    required this.authApi,
    required this.notes,
    required this.comments,
    required this.me,
    required this.notifications,
    required this.profile,
    required this.publish,
    required super.child,
  });

  final ApiClient api;
  final TokenStore tokens;
  final AuthController auth;

  /// 消息 tab 的未读角标
  final ValueNotifier<int> unread;

  final AuthApi authApi;
  final NotesApi notes;
  final CommentsApi comments;
  final MeApi me;
  final NotificationsApi notifications;
  final ProfileApi profile;
  final PublishApi publish;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载：请检查 main.dart 的根组件');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
