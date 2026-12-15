#!/usr/bin/env bash
# 在 macOS 上构建未签名的 FoliaPad IPA（需已安装 Xcode 与 XcodeGen）。
# 用法：bash scripts/build-unsigned-ipa.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "需要在 macOS 上运行（未找到 xcodebuild）。" >&2
  exit 1
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "未找到 xcodegen，请先执行：brew install xcodegen" >&2
  exit 1
fi

xcodegen generate

DERIVED="build/DerivedData"
rm -rf "$DERIVED" build/Payload build/FoliaPad-unsigned.ipa

xcodebuild \
  -project FoliaPad.xcodeproj \
  -scheme FoliaPad \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build

APP="$DERIVED/Build/Products/Release-iphoneos/FoliaPad.app"
if [ ! -d "$APP" ]; then
  echo "构建产物不存在：$APP" >&2
  exit 1
fi

mkdir -p build/Payload
cp -R "$APP" build/Payload/
(cd build && zip -qry FoliaPad-unsigned.ipa Payload)

echo "已生成：$(pwd)/build/FoliaPad-unsigned.ipa"
