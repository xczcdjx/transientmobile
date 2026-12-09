# transientmobile

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## 运行日志

“我的 → 运行日志”可查看本次启动的最近 1000 条日志，支持搜索、筛选、复制、清空和导出分享。日志仅存在内存，进程退出后清空；正式版本保留内存日志，控制台输出仅在调试模式启用。

统一入口为 `lib/utils/app_log.dart`：

```dart
AppLog.info('开始加载播放列表');
try {
  // ...
} catch (error, stack) {
  AppLog.error('加载播放列表失败', error, stack);
}
```

启动入口在同一个 Zone 内初始化 Flutter 并启动应用，捕获未处理的 Dart、Flutter 框架及平台回调异常。播放、缓存和歌词错误也接入统一日志。

Dio 日志仅记录方法、路径、状态码、错误类型和耗时，不记录请求头、查询参数、请求体或响应正文。业务日志请勿手动写入密码、Token 等敏感信息。

使用固定标签的 OpenHarmony `talker_flutter`，导出分享依赖固定提交的鸿蒙 `share_plus` / `share_plus_platform_interface`；当前适配包版本为 7.2.0，覆盖 Talker 声明的 10.x 依赖，使用其兼容的 `Share.shareXFiles` 接口。`path_provider` 复用项目现有鸿蒙实现。请使用 `./flutterw pub get` 和 `./flutterw test`，确保使用项目鸿蒙 SDK。

## 媒体地址与播放音质

通用方法在 `lib/utils/media_url.dart`：`mergeStaticImgLink(link, domain)` 拼接本站媒体路径；`mergeStaticLink(link, domain)` 还会编码路径中的空格、中文和文件名 `#`，保留已有 `%XX` 与查询参数；`concatImgNodeUrl(html, domain)` 用于富文本图片。外部链接保持原样。

图片统一通过 `NetImage` 读取 `sysConfigProvider.staticUrl`，系统媒体封面在发布时使用相同规则处理。系统配置初始化会等待请求结束。

播放前调用 `POST /music/playback/:id` 获取全部可用音源，不依赖列表返回音频地址。播放器控制按钮下方可切换音质并查看格式、码率、采样率等信息；切换保留进度与播放/暂停状态，失败时尝试恢复原音源。音质偏好保存在本地，其他歌曲缺少该音质时回退到接口返回的第一个可用音源。切歌会取消旧音源请求，避免迟到结果覆盖当前歌曲。

## 搜索

搜索页支持全部、单曲、歌手和专辑结果，以及分类联想、最近 10 条历史、分页和失败重试。联想延迟 300 毫秒发送，中文输入组合期间不发请求；新搜索会取消旧请求并丢弃过期结果。

单曲点击即可播放，菜单可设为下一首或加入播放队列；歌手和专辑可进入详情查看并播放歌曲。封面复用统一媒体地址处理，音频地址仍从 `/music/playback/:id` 获取。

接口为 `GET /explore/search`、`GET /explore/searchHint`、`GET /explore/singerDetail`、`GET /explore/albumDetail`。调试模式沿用 `BaseU.baseUrl` 的本地 API 地址；需要连接其他服务时通过 `--dart-define=API_BASE_URL=...` 指定包含 `/client` 的地址。
