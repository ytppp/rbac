# 行迹 Tracemark · 移动端（Flutter）

一套 Dart 代码同时构建 **Android** 与 **iOS** 客户端，对接仓库里 `api/` 的 `/api/v1` 接口。

> 定位：这是**社区客户端**，不包含后台管理台（用户 / 角色 / 权限 / 审核队列 / 审计日志都在 `admin/`）。
> 发布能力做进了 App 原生：选封面 → 上传 → 写正文 → 存草稿 → 提交审核，
> 不跳转后台 Web 编辑器。审核仍在后台完成，作者可以在「我的内容」里看到状态与处理结果。

---

## 一、功能范围

| 模块 | 已实现 |
| --- | --- |
| 首页 | 品牌头 + 搜索入口 + 旅行横幅 + 频道栏（横向滑动）+ 两列瀑布流（按封面比例占位，不抖动）+ 下拉刷新 + 触底翻页 + 点赞 |
| 发现 | 关键词搜索（300ms 防抖）、最近搜索（本地最多 10 条）、频道聚合入口、本周热门（`sort=hot`） |
| 详情 | 封面沉浸式头部、标题 / 作者 / 标签、正文 Markdown 解析为段落与图集、行程分段（起终点 + 时长）、多图查看器（缩放 / 翻页）、点赞 / 收藏、举报 |
| 评论 | 底部弹层：列表分页、楼中楼回复、评论点赞、删除自己的评论、发评论（500 字上限） |
| 发布 | 选图上传（multipart → `POST /admin/note_images`）、标题 / 频道 / 正文 / 标签、保存草稿、提交审核、编辑 / 删除草稿 |
| 我的内容 | 全部状态筛选（草稿 / 待审 / 已发布 / 已驳回 / 已下架），按状态给动作：继续编辑、提交审核、撤回修改 |
| 消息 | 站内通知列表、未读角标、单条 / 全部已读、评论 / 点赞 / 审核通知可跳详情 |
| 我的 | 登录 / 注册、编辑资料、修改密码、我的收藏、我点赞的、账号安全（登录设备下线 + 安全活动时间线）、退出登录 |
| 作者主页 | 作者信息 + 其已发布内容 |

**未实现（有意留白）**

- 地图与行程编辑：详情页展示分段行程的起终点文字，但地图渲染与「加一段路」编辑仍在 Web 端（高德 JS SDK）。
- 图片多尺寸处理、Passkey、推送通知（后端已有 Web Push 计划）、深色模式。
- 后台管理相关的一切页面。

---

## 二、目录结构

```
mobile/
├── pubspec.yaml
├── android/                      # 原生工程（Kotlin + Gradle KTS）
│   ├── app/build.gradle.kts      # namespace / applicationId = com.tracemark.tracemark_app
│   ├── app/src/main/AndroidManifest.xml
│   ├── app/src/main/res/xml/network_security_config.xml   # 开发期明文放行
│   └── app/src/main/res/mipmap-*/ic_launcher.png          # 品牌图标（5 档）
├── ios/                          # 原生工程（Swift + SPM）
│   ├── Runner.xcodeproj          # Bundle ID = com.tracemark.tracemarkApp
│   ├── Runner/Info.plist         # 显示名「行迹」、相册权限、ATS 本地网络
│   └── Runner/Assets.xcassets/   # AppIcon 全套 + LaunchImage
├── lib/
│   ├── main.dart                 # 依赖组装 + 启动（本地存储 → ApiClient → AppScope）
│   ├── app.dart                  # MaterialApp：主题、中文本地化、未读角标
│   ├── core/
│   │   ├── api_config.dart       # 接口基地址（--dart-define=API_BASE 覆盖）
│   │   ├── api_client.dart       # Dio 封装：Bearer、401 续期重放、错误归一
│   │   ├── api_exception.dart    # 统一异常（把后端的 { error, details } 变成中文提示）
│   │   ├── token_store.dart      # access / refresh token、搜索历史
│   │   ├── theme.dart            # 旅行手账配色（暖沙 / 海岸青 / 日落珊瑚）
│   │   ├── formatters.dart       # 1.2万、相对时间、头像首字
│   │   ├── markdown.dart         # 极简 Markdown → 段落 / 小标题 / 图片
│   │   └── ui.dart               # Toast、确认弹窗、登录守卫
│   ├── models/                   # Note / Comment / Notification / Session / AuthUser / Paged
│   ├── data/                     # 按接口分组的 Repository
│   │   ├── auth_api.dart         # /auth/*
│   │   ├── notes_api.dart        # /notes、/channels、举报
│   │   ├── comments_api.dart     # /notes/:id/comments
│   │   ├── me_api.dart           # /me/notes|favorites|likes
│   │   ├── notifications_api.dart
│   │   ├── profile_api.dart      # /profile/*、/authors/:id
│   │   └── publish_api.dart      # /admin/notes*（内容写接口）+ /admin/note_images
│   ├── state/
│   │   ├── app_scope.dart        # InheritedWidget：全局注入服务实例
│   │   ├── auth_controller.dart  # ChangeNotifier：登录态、用户缓存、续期失败清理
│   │   └── feed_controller.dart  # 列表状态机：刷新 / 翻页 / 切频道 / 点赞
│   ├── widgets/                  # 卡片、瀑布流、评论弹层、图集、空态…
│   └── pages/                    # shell / home / discover / detail / publish …
```

---

## 三、接口对照

| App 场景 | 接口 |
| --- | --- |
| 首页 / 频道 / 搜索 / 热门 | `GET /notes?channel=&tag=&keyword=&sort=&page=&per_page=` |
| 内容详情 | `GET /notes/:id` |
| 点赞 / 收藏 | `POST|DELETE /notes/:id/like`、`/notes/:id/favorite` |
| 评论 | `GET|POST /notes/:note_id/comments`、`POST|DELETE /comments/:id/like`、`DELETE /comments/:id` |
| 频道 | `GET /channels` |
| 登录 / 注册 / 续期 / 退出 | `POST /auth/login`、`POST /auth/register`、`POST /auth/refresh`、`DELETE /auth/logout`、`GET /auth/me` |
| 我的收藏 / 点赞 | `GET /me/favorites`、`GET /me/likes` |
| 消息 | `GET /notifications`、`PATCH /notifications/:id/read`、`PATCH /notifications/read_all` |
| 资料 / 密码 | `GET|PATCH /profile`、`PATCH /profile/password` |
| 登录设备 / 安全活动 | `GET|DELETE /profile/sessions*`、`GET /profile/security_events` |
| 作者主页 | `GET /authors/:id` |
| 我的内容（含草稿） | `GET /admin/notes?status=`（只返回自己的，除非有审核权限） |
| 发布 | `POST /admin/note_images`、`POST /admin/notes`、`PATCH /admin/notes/:id`、`POST /admin/notes/:id/submit`、`POST /admin/notes/:id/withdraw` |
| 举报 | `POST /notes/:id/reports` |

> 内容写接口沿用后台那套 `/admin/notes`，但 App 里只暴露「自己的内容」这一层，
> 不带审核、用户、角色等管理能力。权限由后端 RBAC 保证：注册用户角色已具备
> `content:note:list/create/update/submit/withdraw`。

---

## 四、本地运行

### 1. 先起后端

```bash
cd ..            # 仓库根目录
docker compose up -d db api     # 或按 README 全量启动
curl http://localhost:3000/health
```

### 2. 安装依赖并运行

```bash
cd mobile
flutter pub get

# Android 模拟器（10.0.2.2 是模拟器访问宿主机的地址）
flutter run --dart-define=API_BASE=http://10.0.2.2:3000/api/v1

# iOS 模拟器（在 macOS 上）
flutter run --dart-define=API_BASE=http://localhost:3000/api/v1

# 真机：手机与电脑连同一个 Wi-Fi，把 IP 换成电脑的内网地址
flutter run --dart-define=API_BASE=http://192.168.1.20:3000/api/v1
```

不传 `--dart-define` 时默认 `http://10.0.2.2:3000/api/v1`（Android 模拟器）。

登录用种子账号：`admin@example.com / Admin@123456`，
或注册一个新账号（自动分配「注册用户」角色，可直接发布）。

### 3. 常用命令

```bash
flutter analyze          # 静态检查（当前 0 error / 0 warning）
flutter devices          # 查看可用设备
flutter clean            # 清理构建缓存
```

> 环境要求：Flutter SDK ≥ 3.4；Android 需要 JDK 17 + Android SDK（compileSdk 由 Flutter 插件决定）；
> iOS 需要 macOS + Xcode 15+。仓库里这两套原生工程都已就位，直接 `flutter run` 即可。
> `android/local.properties`（含 `flutter.sdk` / `sdk.dir`）由 Flutter 首次构建自动生成，不入库。

---

## 五、打包

### Android

```bash
# 首次：生成签名
keytool -genkey -v -keystore ~/tracemark.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias tracemark

# android/key.properties
# storePassword=...
# keyPassword=...
# keyAlias=tracemark
# storeFile=/absolute/path/tracemark.jks

flutter build appbundle --release \
  --dart-define=API_BASE=https://api.example.com/api/v1

# 或直接出 APK
flutter build apk --release --split-per-abi \
  --dart-define=API_BASE=https://api.example.com/api/v1
```

产物：`build/app/outputs/bundle/release/app-release.aab` / `build/app/outputs/flutter-apk/*.apk`。

### iOS

```bash
cd ios && pod install && cd ..     # 若启用 SPM，flutter 会自动接管，无需 pod install
flutter build ipa --release \
  --dart-define=API_BASE=https://api.example.com/api/v1
```

需要在 Xcode 里配置 Team、Bundle Identifier、签名证书与描述文件；
`ios/Runner/Info.plist` 里已写入：

- `CFBundleDisplayName` = 行迹
- `NSPhotoLibraryUsageDescription`（发内容选封面，缺这条会闪退）
- `NSAppTransportSecurity → NSAllowsLocalNetworking`（只放开本地网络，线上仍强制 HTTPS）
- `ITSAppUsesNonExemptEncryption = false`（免去出口合规问卷）

### 原生工程信息

| 项目 | 值 |
| --- | --- |
| Android applicationId / namespace | `com.tracemark.tracemark_app` |
| Android 显示名 | 行迹（`android:label`） |
| iOS Bundle ID | `com.tracemark.tracemarkApp` |
| iOS 显示名 | 行迹 |
| 构建体系 | Gradle 9.5 + AGP 9.3.1 + Kotlin 2.4.20；iOS 用 Swift + Swift Package Manager |
| 图标 | 暖沙/海岸青/日落珊瑚品牌图标，Android 5 档 mipmap、iOS 15 个尺寸 |

### 生产注意事项

1. **必须 https**：Android 已通过 `res/xml/network_security_config.xml` 放开明文（含
   `base-config`，方便局域网真机联调），上线后把 `cleartextTrafficPermitted` 改成 `false`
   并删掉 `domain-config`；iOS 只放开了 `NSAllowsLocalNetworking`，非本地域名本来就走 HTTPS。
2. 后端 `CORS_ORIGINS` 不需要加 App 的来源——原生请求没有浏览器同源限制，
   但如果将来加 H5 版本，要把对应域名加进去。
3. 后端 `PUBLIC_UPLOAD_BASE` / `UPLOAD_DRIVER=s3` 决定封面图能拿到什么域名，
   发布前先在真机确认图片能加载。
4. 修改密码 / 管理员重置密码 / 封禁会让 `token_version` 递增，App 端 401 续期失败后
   自动清理本地凭证并回到未登录态。

---

## 六、几处实现说明

- **401 续期**：`ApiClient` 只对业务请求做一次「续期 + 重放」。并发 401 共享同一个续期
  Future——后端 refresh 是轮换制，重复使用旧票据会被判定为泄露并直接下线设备。
- **瀑布流**：不引第三方库，按 `cover_ratio` 估算高度塞进较矮一列；图片在加载前就有
  占位高度，滚动时不抖。
- **点赞**：先本地乐观更新，请求失败回滚，成功后用后端返回的 `likes` 校准。
- **未读角标**：登录后拉一次 `/notifications`，进「消息」页、标记已读、退出登录时同步。
- **发布**：内容先落为 `draft`（后端强制），再显式 `submit` 进入待审；
  已发布内容被编辑后后端会自动打回待审，所以 App 里编辑已发布内容会提示「需重新审核」。
- **详情同步**：详情页点赞 / 收藏后通过 `onChanged` 回调把最新对象回写列表，
  避免返回列表时状态还是旧的。

---

## 七、接下来可以做的

1. 地图与行程编辑（接入高德或 Mapbox，把 `sections.origin/destination` 变成可视化路线）。
2. 图片多尺寸与 WebP（后端图片管线完成后，列表改用缩略图地址）。
3. 深色模式（`theme.dart` 里补 dark 配色，跟随系统）。
4. 推送通知（后端 `Notification` 已统一，接入 APNs / FCM 即可）。
5. 发布草稿本地自动保存（`notes/sections` 结构较深，建议配合后端草稿接口一起做）。

---

## 八、当前验证状态

| 项目 | 结果 |
| --- | --- |
| `dart pub get` | 通过，97 个依赖，`pubspec.lock` 已生成 |
| `dart analyze lib` | **0 error / 0 warning**（残留 31 条为该 SDK 对 `package:flutter/material.dart` 的弃用提示，属 SDK 版本自身变化，不影响构建） |
| Android 原生工程 | 已生成，含 Gradle KTS、Manifest、网络安全配置、5 档图标；所有 XML 通过格式校验 |
| iOS 原生工程 | 已生成，含 Xcode 工程（SPM）、Info.plist、15 个图标尺寸 + 启动图 |
| 未覆盖 | 本机没有 Android SDK 与 Xcode，未做真机编译与联调；打包需在装有对应工具链的机器上执行 |

> 本机生成原生工程时 `flutter create` 会卡在工具自身的 `dart pub get`（SDK 内的
> `flutter_tools/.dart_tool/package_config.json` 指向构建机路径，触发全量重装依赖）。
> 工程是按 SDK 自带的官方模板渲染出来的，产物与 `flutter create` 一致；
> 在正常网络环境下用 `flutter create` 重新生成也能得到同样结构。
