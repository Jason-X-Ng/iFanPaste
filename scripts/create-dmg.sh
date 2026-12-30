#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="iFanPaste"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
VERSION="${VERSION:-1.0.0}"
ARCH_LABEL="${ARCH_LABEL:-$(uname -m)}"
DMG_NAME="${APP_NAME}-${VERSION}-${ARCH_LABEL}.dmg"
FINAL_DMG="${DIST_DIR}/${DMG_NAME}"
TMP_DMG="${DIST_DIR}/${APP_NAME}-rw.dmg"
STAGING_DIR="${DIST_DIR}/dmg-staging"

if [[ ! -d "${APP_BUNDLE}" ]]; then
  echo "Error: ${APP_BUNDLE} not found. Run ./scripts/build-app.sh first." >&2
  exit 1
fi

echo "==> Preparing DMG staging directory..."
rm -rf "${STAGING_DIR}" "${TMP_DMG}" "${FINAL_DMG}" "${FINAL_DMG}.sha256"
mkdir -p "${STAGING_DIR}/.background"

cp -R "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGING_DIR}/Applications"

# Generate Aqua pinstripe installer background
VFS_FLAGS=()
CLT_SWIFT_INC="/Library/Developer/CommandLineTools/usr/include/swift"
if [[ -f "${CLT_SWIFT_INC}/module.modulemap" && -f "${CLT_SWIFT_INC}/bridging.modulemap" ]]; then
  VFS_TMP="/tmp/ifanpaste-clt-vfs"
  mkdir -p "${VFS_TMP}"
  : > "${VFS_TMP}/empty.modulemap"
  cat > "${VFS_TMP}/vfs.yaml" <<EOF
{
  "version": 0,
  "case-sensitive": "false",
  "roots": [
    {
      "type": "directory",
      "name": "${CLT_SWIFT_INC}",
      "contents": [
        {
          "type": "file",
          "name": "module.modulemap",
          "external-contents": "${VFS_TMP}/empty.modulemap"
        }
      ]
    }
  ]
}
EOF
  VFS_FLAGS=(-Xcc -ivfsoverlay -Xcc "${VFS_TMP}/vfs.yaml" -vfsoverlay "${VFS_TMP}/vfs.yaml")
fi
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/ifanpaste-clang-cache}"
mkdir -p "${CLANG_MODULE_CACHE_PATH}"
swift ${VFS_FLAGS[@]+"${VFS_FLAGS[@]}"} "${ROOT_DIR}/scripts/generate-icon.swift" --dmg-bg "${STAGING_DIR}/.background/background.png"

echo "==> Creating temporary read/write DMG..."
hdiutil create \
  -volname "${APP_NAME}" \
  -srcfolder "${STAGING_DIR}" \
  -ov \
  -format UDRW \
  -fs HFS+ \
  "${TMP_DMG}"

# Mount and apply custom Aqua Finder window layout (best-effort; skipped cleanly in headless CI)
MOUNT_DIR="/Volumes/${APP_NAME}"
if [[ -d "${MOUNT_DIR}" ]]; then
  hdiutil detach "${MOUNT_DIR}" -force >/dev/null 2>&1 || true
fi

ATTACH_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "${TMP_DMG}")"
DEVICE="$(echo "${ATTACH_OUTPUT}" | awk '/Apple_HFS/{print $1; exit}')"
MOUNT_POINT="$(echo "${ATTACH_OUTPUT}" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')"

if [[ -n "${MOUNT_POINT}" ]]; then
  # Set custom volume icon
  if [[ -f "${DIST_DIR}/AppIcon.icns" ]]; then
    cp "${DIST_DIR}/AppIcon.icns" "${MOUNT_POINT}/.VolumeIcon.icns"
    if command -v SetFile >/dev/null 2>&1; then
      SetFile -a C "${MOUNT_POINT}" || true
    fi
  fi

  # Apply Finder window geometry when WindowServer is available
  if [[ -z "${CI:-}" ]]; then
    osascript <<EOF >/dev/null 2>&1 || true
tell application "Finder"
  tell disk "${APP_NAME}"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {240, 180, 860, 580}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set background picture of viewOptions to file ".background:background.png"
    set position of item "${APP_NAME}.app" of container window to {175, 200}
    set position of item "Applications" of container window to {445, 200}
    close
    open
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF
  fi

  sync
  hdiutil detach "${DEVICE}" -quiet || hdiutil detach "${MOUNT_POINT}" -force
fi

echo "==> Compressing final DMG: ${FINAL_DMG}..."
hdiutil convert "${TMP_DMG}" \
  -format UDZO \
  -imagekey zlib-level=9 \
  -o "${FINAL_DMG}"

rm -rf "${TMP_DMG}" "${STAGING_DIR}"

if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
  echo "==> Signing DMG with Developer ID..."
  codesign --force --timestamp --sign "${CODESIGN_IDENTITY}" "${FINAL_DMG}"
fi

shasum -a 256 "${FINAL_DMG}" | awk '{print $1 "  " "'"${DMG_NAME}"'"}' > "${FINAL_DMG}.sha256"

echo "==> Created installer: ${FINAL_DMG}"
cat "${FINAL_DMG}.sha256"
