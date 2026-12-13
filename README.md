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

## GitHub Actions 桌面打包

工作流位于 `.github/workflows/desktop-build.yml`，仅手动触发，不自动发布 Release。
将本次新增的工作流和 `tool/ci` 文件提交并推送到 GitHub 默认分支后，进入仓库的
**Actions → Build desktop apps → Run workflow**，选择 `all` 或单独平台。
无需在本机重新配置 Windows/Linux 环境变量，也不需要签名密钥或额外的 GitHub Token。

| 平台 | 构建环境 | Artifacts 中的安装包 |
| --- | --- | --- |
| Windows x64 | Windows 2022 | `-Setup.exe` 安装向导，以及包含完整目录的 `.zip` 便携包 |
| Linux x64 | Ubuntu 22.04 | `.deb`、`.AppImage`，以及保留权限和符号链接的 `.tar.gz` |
| macOS ARM64 | macOS 15 | `.app.zip` 和 `.dmg` |

SDK 使用当前项目的鸿蒙 Flutter `3.35.7+ohos-1.0.7`，提交号固定在
`tool/ci/desktop_build.json`。三个共享依赖直接通过 `pubspec.yaml` 引用公共仓库
`xczcdjx/flutter_transfer_harmony_packages`，并固定提交号，本地与 CI 使用相同配置。
shared_preferences 通过根项目 override 统一来源，兼容共享包原来的依赖声明。

CI 会自动下载并缓存 SDK、获取依赖、生成被 Git 忽略的 Freezed/JSON 文件，
执行窗口组件测试，再进行 release 构建。默认使用正式 API，裁剪图标并分离调试符号。
安装包保留 14 天，调试符号单独保留 30 天；下载后按版本备份符号用于还原异常堆栈。
macOS 产物未配置 Developer ID 签名或 Apple 公证；Windows 安装程序未配置代码签名。
首次云端运行仍需验证各平台原生编译与依赖下载，构建成功不代表已完成播放功能的实机测试。

更新 SDK 时修改 `tool/ci/desktop_build.json` 中的提交号；更新共享包时修改
`pubspec.yaml` 中的三个 Git ref，再运行 `./flutterw pub get` 更新锁文件。
若共享包仓库以后改为私有，需要另行配置有权读取该仓库的凭据。

## macOS Universal 打包

在 macOS 上生成同时支持 Intel `x86_64` 和 Apple Silicon `arm64` 的 `.app` 与 `.dmg`：

```bash
FLUTTER_XCODE_ARCHS="x86_64 arm64" FLUTTER_XCODE_ONLY_ACTIVE_ARCH=NO \
./flutterw build macos --release \
  --tree-shake-icons \
  --split-debug-info=build/symbols/macos &&
./tool/build_macos_dmg.sh --skip-build --universal
```

等价的一键命令为 `./tool/build_macos_dmg.sh --universal`。
`--universal` 会在制作 DMG 前校验 `.app` 中所有 Mach-O 原生二进制的双架构支持，
包括主程序、Dart AOT、Flutter 引擎及插件；缺少任一架构时终止打包。
当前项目 SDK 的普通 release 构建默认也会生成双架构；这里显式指定 Xcode 的架构设置，
无需添加该 SDK 不支持的 `--target-platform` 参数。
产物为 `build/macos/Build/Products/Release/Transient Music.app` 和
`build/macos/dmg/Transient Music.dmg`，Universal 版本仍使用这两个路径。

## Windows 本机快速打包

1. 安装 Git for Windows。
2. 安装 Visual Studio 2022，勾选 **使用 C++ 的桌面开发**（含推荐的 Windows SDK 和 CMake 工具）。不是 VS Code。
3. 在 Windows 设置中开启开发者模式，使 Flutter 能创建插件符号链接；然后重新打开 PowerShell。
4. 安装 Inno Setup 6.3 或更新版本：`winget install --id JRSoftware.InnoSetup -e`。
5. 克隆 `dev` 分支，在项目根目录执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\build_windows.ps1
```

脚本自动准备固定版本的鸿蒙 Flutter、下载依赖、生成实体、构建 release 并生成 ZIP 和 EXE 安装程序。
SDK 与 Pub 缓存放在项目的 `.toolchains/`，后续会复用；无需 Python，也无需手动添加系统 PATH。
GitCode HTTPS/LFS 设置和镜像地址仅对本次脚本调用生效，结束后恢复原环境变量。
原始构建目录为 `build/windows/x64/runner/Release/`，打包产物位于：

- `build/dist/Transient-Music-windows-x64-Setup.exe`
- `build/dist/Transient-Music-windows-x64.zip`

安装程序默认安装到当前用户目录，提供开始菜单入口、可选桌面快捷方式和卸载入口，
相同架构的新版本会复用安装位置。ZIP 和安装程序都包含 app-local VC++ 运行库，
从 Visual Studio 的 `VC/Redist/MSVC` 目录获取，PDB 调试文件单独保存到 `build/symbols/windows/native/`。

应用的播放链路使用 `just_audio`，Windows 通过固定版本的 `just_audio_windows` 接入 WinRT MediaPlayer。
`audioplayers_windows` 不能代替这个后端。执行 pub get 后 Flutter 会自动生成插件注册和 CMake 链接配置，
完整 Release、ZIP 和安装程序中均需包含 `just_audio_windows_plugin.dll`；打包脚本缺少该 DLL 时会终止，
要求重新获取依赖并编译。新增依赖后，已有的旧 Release 目录需要重建，不能仅重新压缩。
流式缓存还会在写入流关闭后才提交 `.part` 文件，提交成功再显示 100%；下载或提交失败会写入运行日志。

已经执行过 `flutter build windows --release` 时，无需重新编译，直接打包：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\package_windows.ps1
```

只准备环境并查看诊断：在命令末尾加 `-SetupOnly`。
桌面构建关闭鸿蒙平台工具检查，因此无需安装 DevEco/Harmony SDK。
Flutter 的平台开关会保留在 Windows 当前用户配置中；以后需要在这台 Windows 机器构建鸿蒙时，
用同一 SDK 执行 `flutter config --enable-ohos`，并配置相应 SDK。

## Docker Compose 本地 Linux 打包

在安装并启动 Docker Desktop / Docker Engine 后，于项目根目录执行：

```bash
docker compose run --rm --build build-linux
```

Compose 会准备 Ubuntu 22.04 的 Linux x64 编译环境，自动下载固定版本的鸿蒙 Flutter，
关闭桌面构建不需要的鸿蒙 SDK 检查，下载依赖、生成实体、执行窗口组件测试并打包。
SDK 和 Pub 缓存保存在 Docker 命名卷，后续运行会复用。
项目源码只读挂载，容器内单独编译，不覆盖本机 macOS/Windows 的构建缓存。

成功后的产物：

- `build/docker/linux/Transient-Music-linux-x64.tar.gz`：完整 Linux 应用目录。
- `build/docker/linux/Transient-Music-linux-x64.deb`：Debian/Ubuntu 安装包，包含应用菜单入口及图标。
- `build/docker/linux/Transient-Music-linux-x64.AppImage`：可执行 AppImage。
- `build/docker/linux/Transient-Music-linux-x64-symbols.tar.gz`：调试符号，单独保存。

本机 Linux 原生构建后，也可以运行 `python3 tool/ci/package_desktop.py linux --arch x64`，
输出位于 `build/dist/`；需要安装 `dpkg-dev desktop-file-utils file squashfs-tools`。
打包会下载固定版本并校验 SHA256 的 appimagetool 和 AppImage runtime，
通过 `unsquashfs` 解包工具后执行内部 AppRun，避免 Apple Silicon 上跨架构容器直接运行
AppImage 时的 `Exec format error`；构建过程无需 FUSE 或特权容器。
Compose 将工具缓存在同一命名卷中。

安装和运行示例：

```bash
sudo apt install ./build/docker/linux/Transient-Music-linux-x64.deb
chmod +x build/docker/linux/Transient-Music-linux-x64.AppImage
./build/docker/linux/Transient-Music-linux-x64.AppImage
```

Linux 产物面向 Ubuntu 22.04 或兼容的新系统，使用系统的 GTK 3、OpenGL 和 GStreamer。
Linux 的 `just_audio` 播放通过 `just_audio_media_kit` 接入系统 libmpv，应用启动时先注册该后端；
Windows 继续使用 `just_audio_windows`，macOS、手机及鸿蒙沿用各自实现。
Actions 和 Compose 的 Ubuntu 22.04 环境会安装 `libmpv1`，`.deb` 声明 `libmpv2 | libmpv1` 依赖。
使用 AppImage 或 tar.gz 的目标机器也需安装 libmpv；Ubuntu 22.04 可执行 `sudo apt install libmpv1`，
其他发行版安装对应的 libmpv 运行库。Linux 打包会检查 `libmedia_kit_libs_linux_plugin.so` 是否已进入 bundle。
`.deb` 会声明运行库依赖并推荐音频插件；AppImage 保留 Flutter 应用及插件，
不打包整套系统图形/音频库，目标系统也需安装这些运行库。
若运行 AppImage 的环境无法挂载 FUSE，可加 `--appimage-extract-and-run` 参数。

Linux 宽屏侧栏和播放条使用半透明面板，避免这两处 `BackdropFilter` 在部分 Linux/Mesa
渲染环境中引发整窗闪黑。面板内控件有独立重绘边界；其他平台仍保留原有背景模糊。
这是针对界面闪烁的兼容处理，实际 GPU/桌面环境仍需用新构建验证。

Apple Silicon Mac 上也可执行；这里固定为 `linux/amd64`，通过模拟构建 x64 应用，
速度会比原生 Linux x64 慢。该服务用于构建，不运行桌面 GUI，也不生成 Windows/macOS 安装包。
源码更新后直接再次运行同一命令即可。修改原生依赖或 Dockerfile 后，`--build` 会重建镜像。

CI 与 Compose 共用 `tool/ci/prepare_desktop.sh`，每次都显式执行
`flutter config --no-enable-ohos`。若 Actions 日志仍在 pub get 后报 `No Hmos SDK found`，
请新建一次工作流，选择最新 `dev` 提交；旧构建记录的重跑不会更新其工作流版本。

Docker 的 Ubuntu 软件源默认使用阿里云镜像；如需切换，可通过 `APT_MIRROR` 指定，例如：

```bash
APT_MIRROR=http://archive.ubuntu.com/ubuntu docker compose run --rm --build build-linux
```
