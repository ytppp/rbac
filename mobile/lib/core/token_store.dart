import 'package:shared_preferences/shared_preferences.dart';

/// 登录凭证的本地存储。
///
/// 后端是「短效 access + 长效 refresh」双 token：
///   - access 默认 2 小时（JWT_ACCESS_EXPIRE_HOURS）
///   - refresh 默认 7 天（JWT_REFRESH_EXPIRE_DAYS）
/// 每次续期后端都会换一对新的 token（refresh 轮换），所以这里必须成对写入。
///
/// 说明：v1 用 SharedPreferences 简单落地。若要防越狱设备读取，
/// 可换成 flutter_secure_storage（Keychain / Keystore），对外接口不变。
class TokenStore {
  TokenStore(this._prefs);

  final SharedPreferences _prefs;

  static const _keyAccess = 'tracemark_access_token';
  static const _keyRefresh = 'tracemark_refresh_token';
  static const _keyUser = 'tracemark_user_json';
  static const _keySearches = 'tracemark_searches';

  String? get accessToken => _prefs.getString(_keyAccess);
  String? get refreshToken => _prefs.getString(_keyRefresh);
  String? get cachedUser => _prefs.getString(_keyUser);

  bool get hasSession =>
      (accessToken?.isNotEmpty ?? false) || (refreshToken?.isNotEmpty ?? false);

  Future<void> save({required String access, required String refresh}) async {
    await _prefs.setString(_keyAccess, access);
    await _prefs.setString(_keyRefresh, refresh);
  }

  Future<void> saveUser(String json) async {
    await _prefs.setString(_keyUser, json);
  }

  Future<void> clear() async {
    await _prefs.remove(_keyAccess);
    await _prefs.remove(_keyRefresh);
    await _prefs.remove(_keyUser);
  }

  /// 搜索历史（发现页），最多保留 10 条
  List<String> get recentSearches =>
      _prefs.getStringList(_keySearches) ?? const [];

  Future<void> pushRecentSearch(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return;

    final list = recentSearches.where((item) => item != trimmed).toList()
      ..insert(0, trimmed);
    await _prefs.setStringList(_keySearches, list.take(10).toList());
  }

  Future<void> clearRecentSearches() async {
    await _prefs.remove(_keySearches);
  }
}
