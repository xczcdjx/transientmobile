# 创建项目
flutter create \
  --template=app \
  --platforms=android,ios,ohos,web,windows,macos,linux \
  --org com.djx \
  --project-name  flutter_all_test\
  -a kotlin \
  -i swift \
  --empty \
flutter_all_test
# 生成.g实体类工厂函数
dart run build_runner build --delete-conflicting-outputs --build-filter="lib/models/**"

# Android
# 打包
./flutterw build apk --release
# R8 分包优化
./flutterw build apk --release --split-per-abi --target-platform android-arm,android-arm64
# arm平台
./flutterw build apk --release --target-platform android-arm,android-arm64

# macOS（在 macOS 上执行）：生成 .app 和 .dmg
./flutterw build macos --release \
  --tree-shake-icons \
  --split-debug-info=build/symbols/macos &&
./tool/build_macos_dmg.sh --skip-build

# macOS Universal（Intel + Apple Silicon）：生成双架构 .app 和 .dmg
FLUTTER_XCODE_ARCHS="x86_64 arm64" FLUTTER_XCODE_ONLY_ACTIVE_ARCH=NO \
./flutterw build macos --release \
  --tree-shake-icons \
  --split-debug-info=build/symbols/macos &&
./tool/build_macos_dmg.sh --skip-build --universal
# 也可以一条命令完成构建、架构校验及 DMG 打包：
# ./tool/build_macos_dmg.sh --universal

# Windows（在 Windows PowerShell 中执行，Flutter SDK 已加入 PATH）
# 生成完整 Release 目录，不能只分发其中的 .exe
flutter build windows --release --tree-shake-icons --split-debug-info=build/symbols/windows
# 压缩为便携 ZIP（x64）
Compress-Archive -Path "build/windows/x64/runner/Release/*" -DestinationPath "build/windows/Transient-Music-windows-x64.zip" -Force

# Linux（在 Linux 上执行）：生成完整 bundle 目录
./flutterw build linux --release \
  --tree-shake-icons \
  --split-debug-info=build/symbols/linux
# 压缩为便携 tar.gz（x64）；ARM64 对应目录为 arm64
tar -czf build/linux/Transient-Music-linux-x64.tar.gz -C build/linux/x64/release/bundle .

docker compose run --rm --build build-linux
