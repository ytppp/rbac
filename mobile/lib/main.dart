import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/token_store.dart';
import 'data/auth_api.dart';
import 'data/comments_api.dart';
import 'data/me_api.dart';
import 'data/notes_api.dart';
import 'data/notifications_api.dart';
import 'data/profile_api.dart';
import 'data/publish_api.dart';
import 'state/app_scope.dart';
import 'state/auth_controller.dart';

/// 启动流程：
///   1. 初始化本地存储（token / 搜索历史）
///   2. 组装 HTTP 客户端与各业务接口
///   3. 挂上全局依赖容器，再交给 MaterialApp
///   4. 后台静默校验登录态（不阻塞首帧）
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final tokens = TokenStore(prefs);
  final api = ApiClient(tokens);

  final authApi = AuthApi(api);
  final profileApi = ProfileApi(api);
  final auth = AuthController(
    api: api,
    tokens: tokens,
    authApi: authApi,
    profileApi: profileApi,
  );

  runApp(
    AppScope(
      api: api,
      tokens: tokens,
      auth: auth,
      unread: ValueNotifier<int>(0),
      authApi: authApi,
      notes: NotesApi(api),
      comments: CommentsApi(api),
      me: MeApi(api),
      notifications: NotificationsApi(api),
      profile: profileApi,
      publish: PublishApi(api),
      child: const TracemarkApp(),
    ),
  );

  // 首帧之后恢复登录态，避免启动卡在网络上
  auth.bootstrap();
}
