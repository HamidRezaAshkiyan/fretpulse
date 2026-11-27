#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MACOS_DIR="${REPO_ROOT}/macos"
DIST_DIR="${MACOS_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/FretPulse.app"
VERSION="${1:-1.0.0}"
TAG="v${VERSION#v}"
CLEAN_VERSION="${TAG#v}"

echo "==> Running FretPulseCore self-tests..."
cd "${MACOS_DIR}"
swift run FretPulseSelfTest

echo "==> Building FretPulse ${CLEAN_VERSION} (release)..."
swift build -c release --product FretPulse
BIN_PATH="$(swift build -c release --show-bin-path)/FretPulse"

echo "==> Packaging ${APP_BUNDLE}..."
rm -rf "${DIST_DIR}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/FretPulse"
chmod +x "${APP_BUNDLE}/Contents/MacOS/FretPulse"

if [ -f "${REPO_ROOT}/assets/AppIcon.icns" ]; then
  cp "${REPO_ROOT}/assets/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
fi

cat > "${APP_BUNDLE}/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>FretPulse</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.fretpulse.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>FretPulse</string>
    <key>CFBundleDisplayName</key>
    <string>FretPulse</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${CLEAN_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>FretPulse uses your microphone for real-time chromatic and automatic guitar string pitch detection.</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"

ZIP_PATH="${DIST_DIR}/FretPulse-${TAG}-macos-arm64.zip"
DMG_PATH="${DIST_DIR}/FretPulse-${TAG}-macos-arm64.dmg"

echo "==> Creating ZIP archive: ${ZIP_PATH}"
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

echo "==> Creating DMG installer: ${DMG_PATH}"
STAGING_DIR="${DIST_DIR}/dmg-staging"
mkdir -p "${STAGING_DIR}"
cp -R "${APP_BUNDLE}" "${STAGING_DIR}/FretPulse.app"
ln -s /Applications "${STAGING_DIR}/Applications"
hdiutil create -volname "FretPulse ${TAG}" -srcfolder "${STAGING_DIR}" -ov -format UDZO "${DMG_PATH}" >/dev/null
rm -rf "${STAGING_DIR}"

echo "==> Build complete!"
ls -lh "${DIST_DIR}"
