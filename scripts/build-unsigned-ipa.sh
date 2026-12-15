#!/usr/bin/env bash
# 在 macOS 上构建未签名的 FoliaPad IPA。
# 只需要 Xcode 命令行工具（xcrun / swiftc / actool / zip），不依赖 XcodeGen、Homebrew 或 CocoaPods。
# 用法：bash scripts/build-unsigned-ipa.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="FoliaPad"
BUNDLE_ID="com.foliapad.app"
MARKETING_VERSION="1.0.0"
BUILD_VERSION="1"
MIN_IOS="16.0"

if ! command -v xcrun >/dev/null 2>&1; then
  echo "需要在 macOS 上运行（未找到 xcrun / Xcode）。" >&2
  exit 1
fi

SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"
rm -rf "$BUILD_DIR/Payload" "$APP" "$BUILD_DIR/$APP_NAME-unsigned.ipa" "$BUILD_DIR/partial-info.plist"
mkdir -p "$APP"

echo "==> Compiling Swift sources (arm64, iOS $MIN_IOS+)"
xcrun --sdk iphoneos swiftc \
  -target "arm64-apple-ios${MIN_IOS}" \
  -sdk "$SDK_PATH" \
  -module-name "$APP_NAME" \
  -parse-as-library \
  -O \
  -framework UIKit -framework WebKit -framework AVFoundation \
  -o "$APP/$APP_NAME" \
  FoliaPad/*.swift

echo "==> Compiling asset catalog (AppIcon)"
xcrun actool FoliaPad/Assets.xcassets \
  --compile "$APP" \
  --platform iphoneos \
  --minimum-deployment-target "$MIN_IOS" \
  --target-device iphone --target-device ipad \
  --app-icon AppIcon \
  --output-partial-info-plist "$BUILD_DIR/partial-info.plist" \
  --output-format human-readable-text >/dev/null

echo "==> Assembling Info.plist"
python3 - "$BUILD_DIR/partial-info.plist" "$APP/Info.plist" "$APP_NAME" "$BUNDLE_ID" "$MARKETING_VERSION" "$BUILD_VERSION" <<'PY'
import plistlib
import sys

partial_path, out_path, name, bundle_id, version, build = sys.argv[1:7]

with open("FoliaPad/Info.plist", "rb") as f:
    info = plistlib.load(f)

substitutions = {
    "$(EXECUTABLE_NAME)": name,
    "$(PRODUCT_BUNDLE_IDENTIFIER)": bundle_id,
    "$(PRODUCT_NAME)": name,
    "$(MARKETING_VERSION)": version,
    "$(CURRENT_PROJECT_VERSION)": build,
}


def substitute(value):
    if isinstance(value, str):
        return substitutions.get(value, value)
    if isinstance(value, dict):
        return {k: substitute(v) for k, v in value.items()}
    if isinstance(value, list):
        return [substitute(v) for v in value]
    return value


info = substitute(info)

try:
    with open(partial_path, "rb") as f:
        partial = plistlib.load(f)
    for key, value in partial.items():
        info.setdefault(key, value)
except FileNotFoundError:
    pass

with open(out_path, "wb") as f:
    plistlib.dump(info, f, fmt=plistlib.FMT_XML)
print("Info.plist written:", out_path)
PY

echo "==> Packaging IPA"
mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP" "$BUILD_DIR/Payload/"
(cd "$BUILD_DIR" && rm -f "$APP_NAME-unsigned.ipa" && zip -qry "$APP_NAME-unsigned.ipa" Payload)

echo "已生成：$(pwd)/$BUILD_DIR/$APP_NAME-unsigned.ipa"
