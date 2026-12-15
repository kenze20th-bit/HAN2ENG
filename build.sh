#!/bin/bash
# 한/영 전환기 .app 빌드 스크립트
#   - 아이콘 생성 (MakeIcon.swift)
#   - Swift 소스 컴파일
#   - .app 번들 조립 (Info.plist, 아이콘, binary)
#   - 서명 (기본: ad-hoc) 및 배포용 zip, DMG 생성
set -e
cd "$(dirname "$0")"

APP_NAME="한영전환기"
BINARY_NAME="haneng-toggle"
BUNDLE_ID="com.han2eng.toggle"
MIN_MACOS="13.0"      # Info.plist의 LSMinimumSystemVersion과 같아야 함
DIST_NAME="HAN2ENG"   # 배포 파일 이름 (GitHub은 한글 파일 이름을 받지 못함)
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RESOURCES_DIR="${CONTENTS}/Resources"
ICON_TMP="${BUILD_DIR}/icon_tmp"
ICONSET="${BUILD_DIR}/AppIcon.iconset"

echo "🔨 빌드 시작..."

# 기존 빌드 정리
rm -rf "${BUILD_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}" "${ICON_TMP}"

# 1) 아이콘 마스터 PNG 생성
echo "🎨 아이콘 생성..."
swiftc -O -o "${BUILD_DIR}/make_icon" Tools/MakeIcon.swift -framework AppKit
"${BUILD_DIR}/make_icon" "${ICON_TMP}/master.png"

# 2) 아이콘셋 (iconutil 요구 형식)
echo "🖼️  아이콘셋..."
mkdir -p "${ICONSET}"
for s in 16 32 128 256 512; do
  sips -z "$s" "$s" "${ICON_TMP}/master.png" --out "${ICONSET}/icon_${s}x${s}.png" > /dev/null
  sips -z "$((s*2))" "$((s*2))" "${ICON_TMP}/master.png" --out "${ICONSET}/icon_${s}x${s}@2x.png" > /dev/null
done
sips -z 1024 1024 "${ICON_TMP}/master.png" --out "${ICONSET}/icon_512x512@2x.png" > /dev/null

iconutil -c icns "${ICONSET}" -o "${RESOURCES_DIR}/AppIcon.icns"

# 3) Swift 소스 컴파일: Apple Silicon + Intel 유니버설, macOS ${MIN_MACOS} 이상
#    (-target을 생략하면 빌드한 Mac의 macOS 버전 이상에서만 실행되는 앱이 된다)
echo "🔨 binary 컴파일 (arm64 + x86_64, macOS ${MIN_MACOS}+)..."
for ARCH in arm64 x86_64; do
  swiftc -O \
    -target "${ARCH}-apple-macos${MIN_MACOS}" \
    -o "${BUILD_DIR}/${BINARY_NAME}-${ARCH}" \
    Sources/*.swift \
    -framework AppKit \
    -framework Carbon \
    -framework ServiceManagement
done
lipo -create -output "${MACOS_DIR}/${BINARY_NAME}" \
  "${BUILD_DIR}/${BINARY_NAME}-arm64" "${BUILD_DIR}/${BINARY_NAME}-x86_64"
rm -f "${BUILD_DIR}/${BINARY_NAME}-arm64" "${BUILD_DIR}/${BINARY_NAME}-x86_64"

# 4) Info.plist
cat > "${CONTENTS}/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>
    <string>${BINARY_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>${MIN_MACOS}</string>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>ITSAppUsesNonExemptEncryption</key>
    <false/>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 한/영 전환기</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

# 5) PkgInfo
echo -n "APPL????" > "${CONTENTS}/PkgInfo"

# 6) 서명
#    기본은 ad-hoc(서명 없이 직접 배포). 개발자 인증서가 있으면:
#      SIGN_IDENTITY="Developer ID Application: 이름 (TEAMID)" ./build.sh
#    앱스토어용 샌드박스 빌드:  APP_STORE=1 ./build.sh
echo "🔏 서명..."
SIGN_ARGS=(--force --sign "${SIGN_IDENTITY:--}")
if [ -z "${SIGN_IDENTITY:-}" ]; then
  # ad-hoc 서명은 기본적으로 빌드마다 바뀌는 해시값(cdhash)으로 앱을 식별한다.
  # 그러면 다시 빌드할 때마다 macOS가 다른 앱으로 보고 "입력 모니터링" 권한이 풀린다.
  # 번들 ID로 식별하게 해서 한 번 허용한 권한이 빌드 후에도 유지되게 한다.
  SIGN_ARGS+=(-r="designated => identifier \"${BUNDLE_ID}\"")
fi
if [ "${APP_STORE:-0}" = "1" ]; then
  SIGN_ARGS+=(--entitlements HAN2ENG.entitlements)
  echo "   (App Sandbox 적용)"
fi
codesign "${SIGN_ARGS[@]}" "${APP_BUNDLE}"

# 7) 배포용 zip (GitHub Releases에 올릴 파일)
ditto -c -k --keepParent "${APP_BUNDLE}" "${BUILD_DIR}/${DIST_NAME}.zip"

# 8) 배포용 DMG (열면 앱과 "응용 프로그램" 바로가기가 보임 → 끌어다 놓아 설치)
echo "💿 DMG 생성..."
DMG_STAGE="${BUILD_DIR}/dmg_stage"
DMG_PATH="${BUILD_DIR}/${DIST_NAME}.dmg"
mkdir -p "${DMG_STAGE}"
ditto "${APP_BUNDLE}" "${DMG_STAGE}/${APP_NAME}.app"
ln -s /Applications "${DMG_STAGE}/응용 프로그램"
hdiutil create -quiet -volname "${APP_NAME}" -srcfolder "${DMG_STAGE}" \
  -fs HFS+ -format UDZO -ov "${DMG_PATH}"
rm -rf "${DMG_STAGE}"
if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --sign "${SIGN_IDENTITY}" "${DMG_PATH}"
fi

echo ""
echo "✅ 빌드 완료: ${APP_BUNDLE}"
echo "📦 배포용 zip: ${BUILD_DIR}/${DIST_NAME}.zip"
echo "💿 배포용 DMG: ${BUILD_DIR}/${DIST_NAME}.dmg"
echo ""
echo "실행 방법:"
echo "  open \"${APP_BUNDLE}\""
echo "  또는 Finder에서 ${APP_NAME}.app을 /Applications로 드래그"
