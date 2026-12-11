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

# 桌面端打包 .app .dmg
./flutterw build macos --release \
  --tree-shake-icons \
  --split-debug-info=build/symbols/macos &&
./tool/build_macos_dmg.sh --skip-build
