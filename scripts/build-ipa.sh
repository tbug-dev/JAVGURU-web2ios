#!/usr/bin/env bash
# 如果你有 Mac（装了 Xcode），运行这个脚本就能直接得到未签名 IPA。
# 用法：bash scripts/build-ipa.sh
set -euo pipefail

cd "$(dirname "$0")/.."
echo "==> 工作目录: $(pwd)"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "错误：没有找到 xcodebuild，请先安装 Xcode 并执行 sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "==> 正在安装 XcodeGen ..."
  if command -v brew >/dev/null 2>&1; then
    brew install xcodegen
  else
    echo "错误：没有 brew，无法自动安装 XcodeGen。请先装 Homebrew，或手动安装 XcodeGen。" >&2
    exit 1
  fi
fi

echo "==> 生成 Xcode 工程"
xcodegen generate

echo "==> 编译（Release / 不签名）"
rm -rf build
xcodebuild \
  -project JavGuru.xcodeproj \
  -target JavGuru \
  -configuration Release \
  -sdk iphoneos \
  SYMROOT="$PWD/build" \
  OBJROOT="$PWD/build/obj" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  build

APP_PATH="$(find build -type d -name 'JavGuru.app' -print -quit)"
if [ -z "$APP_PATH" ]; then
  echo "错误：没有找到 JavGuru.app" >&2
  exit 1
fi
echo "==> 产物: $APP_PATH"
lipo -info "$APP_PATH/JavGuru" || true

echo "==> 打包 IPA"
rm -rf build/Payload JavGuru-unsigned.ipa
mkdir -p build/Payload
cp -R "$APP_PATH" build/Payload/
( cd build && zip -qry ../JavGuru-unsigned.ipa Payload )

echo ""
echo "完成！未签名 IPA: $(pwd)/JavGuru-unsigned.ipa"
ls -lh JavGuru-unsigned.ipa
