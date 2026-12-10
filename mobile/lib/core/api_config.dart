/// 接口地址配置。
///
/// 后端 api/ 所有接口都挂在 `/api/v1` 前缀下，这里只配到 `/api/v1` 为止。
/// 各平台默认值不同，所以启动时用 `--dart-define` 覆盖：
///
/// ```bash
/// # Android 模拟器（10.0.2.2 是宿主机在模拟器里的地址）
/// flutter run --dart-define=API_BASE=http://10.0.2.2:3000/api/v1
/// # iOS 模拟器
/// flutter run --dart-define=API_BASE=http://localhost:3000/api/v1
/// # 真机（手机与电脑同一局域网，换成电脑的内网 IP）
/// flutter run --dart-define=API_BASE=http://192.168.1.10:3000/api/v1
/// ```
class ApiConfig {
  const ApiConfig._();

  /// 接口基地址。
  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );

  /// 社区端站点地址：发布走 admin 编辑器时用它拼 `/sso` 链接。
  static const String siteBase = String.fromEnvironment(
    'SITE_BASE',
    defaultValue: 'http://localhost:3001',
  );

  /// 列表默认每页条数（后端上限 100）。
  static const int pageSize = 20;

  /// 是否使用 https（真机生产包必须为 true）。
  static bool get isSecure => baseUrl.startsWith('https://');
}
