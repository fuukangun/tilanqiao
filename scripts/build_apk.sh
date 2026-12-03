#!/usr/bin/env bash
#
# 提篮桥 release APK 构建。
#
# 产物统一命名为：tilanqiao-<版本号>-<时间戳>.apk
#   例：dist/tilanqiao-1.5.0-20261203-194459.apk
#
# - 版本号取自 pubspec.yaml 的 version 字段，去掉 `+build` 号（1.5.0+7 → 1.5.0）
# - 时间戳为构建完成时的本地时间 yyyyMMdd-HHmmss
# - 原始产物 build/app/outputs/flutter-apk/app-release.apk 保留不动，
#   这里只是复制一份到 dist/，`flutter clean` 不会带走它
#
# 用法：scripts/build_apk.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# 项目使用隔离工具链，不依赖系统 Flutter / JDK / SDK。
export PATH="$HOME/.tilanqiao-build-tools/flutter/bin:$PATH"
export JAVA_HOME="$HOME/.tilanqiao-build-tools/jdk17/Contents/Home"
export ANDROID_HOME="$HOME/.tilanqiao-build-tools/android-sdk"

VERSION="$(
  grep -E '^version:' pubspec.yaml \
    | head -1 \
    | sed -E 's/^version:[[:space:]]*//; s/\+.*$//; s/[[:space:]]*$//'
)"
if [ -z "$VERSION" ]; then
  echo "错误：读不到 pubspec.yaml 里的 version 字段" >&2
  exit 1
fi

# 必须在当前 shell 前台执行：后台任务会被文件策略拦成
# "Brokered two-path operation is not allowed by file policy"。
flutter build apk --release

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT_DIR="$ROOT/dist"
mkdir -p "$OUT_DIR"
TARGET="$OUT_DIR/tilanqiao-$VERSION-$STAMP.apk"

cp build/app/outputs/flutter-apk/app-release.apk "$TARGET"
echo "✓ $TARGET"
