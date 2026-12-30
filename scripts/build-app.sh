#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="iFanPaste"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
UNIVERSAL=false

for arg in "$@"; do
  case "$arg" in
    --universal) UNIVERSAL=true ;;
  esac
done

mkdir -p "${DIST_DIR}"

# Detect macOS CLT incremental-upgrade duplicate SwiftBridging modulemap bug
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

compile_direct_arch() {
  local arch="$1"
  local out_bin="$2"
  local work="/tmp/ifanpaste-direct-${arch}"
  local sdk
  sdk="$(xcrun --show-sdk-path)"
  rm -rf "${work}"
  mkdir -p "${work}"

  echo "==> Compiling ${APP_NAME} directly via swiftc (${arch})..."
  swiftc -swift-version 6 -O -parse-as-library -emit-module -emit-library \
    ${VFS_FLAGS[@]+"${VFS_FLAGS[@]}"} \
    -module-name iFanPasteCore \
    -target "${arch}-apple-macosx12.0" \
    -sdk "${sdk}" \
    -o "${work}/libiFanPasteCore.a" \
    -static \
    -emit-module-path "${work}/iFanPasteCore.swiftmodule" \
    "${ROOT_DIR}"/Sources/iFanPasteCore/Models/*.swift \
    "${ROOT_DIR}"/Sources/iFanPasteCore/Security/*.swift \
    "${ROOT_DIR}"/Sources/iFanPasteCore/Clipboard/*.swift \
    "${ROOT_DIR}"/Sources/iFanPasteCore/Storage/*.swift \
    "${ROOT_DIR}"/Sources/iFanPasteCore/Sync/*.swift

  swiftc -swift-version 6 -O -parse-as-library \
    ${VFS_FLAGS[@]+"${VFS_FLAGS[@]}"} \
    -target "${arch}-apple-macosx12.0" \
    -sdk "${sdk}" \
    -I "${work}" \
    "${work}/libiFanPasteCore.a" \
    -framework AppKit -framework SwiftUI -framework Carbon -framework IOKit -framework Security \
    -framework CryptoKit -framework CloudKit -framework LocalAuthentication \
    -framework ServiceManagement \
    -o "${out_bin}" \
    "${ROOT_DIR}"/Sources/iFanPaste/App/*.swift \
    "${ROOT_DIR}"/Sources/iFanPaste/Design/*.swift \
    "${ROOT_DIR}"/Sources/iFanPaste/Services/*.swift \
    "${ROOT_DIR}"/Sources/iFanPaste/Views/*.swift
}

echo "==> Building ${APP_NAME} (v${VERSION}, build ${BUILD_NUMBER})..."
cd "${ROOT_DIR}"

if [[ "${#VFS_FLAGS[@]}" -eq 0 ]]; then
  if [[ "${UNIVERSAL}" == "true" ]]; then
    echo "==> Building Universal Binary (arm64 + x86_64) via SwiftPM..."
    swift build -c release --arch arm64
    swift build -c release --arch x86_64
    ARM_BIN="$(swift build -c release --arch arm64 --show-bin-path)/${APP_NAME}"
    X86_BIN="$(swift build -c release --arch x86_64 --show-bin-path)/${APP_NAME}"
    BINARY_PATH="${DIST_DIR}/${APP_NAME}-universal"
    lipo -create "${ARM_BIN}" "${X86_BIN}" -output "${BINARY_PATH}"
  else
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
    BINARY_PATH="${BIN_DIR}/${APP_NAME}"
  fi
else
  echo "==> Detected macOS CLT duplicate modulemap; using direct swiftc release build..."
  if [[ "${UNIVERSAL}" == "true" ]]; then
    compile_direct_arch arm64 "${DIST_DIR}/${APP_NAME}-arm64"
    compile_direct_arch x86_64 "${DIST_DIR}/${APP_NAME}-x86_64"
    BINARY_PATH="${DIST_DIR}/${APP_NAME}-universal"
    lipo -create "${DIST_DIR}/${APP_NAME}-arm64" "${DIST_DIR}/${APP_NAME}-x86_64" -output "${BINARY_PATH}"
    rm -f "${DIST_DIR}/${APP_NAME}-arm64" "${DIST_DIR}/${APP_NAME}-x86_64"
  else
    NATIVE_ARCH="$(uname -m)"
    BINARY_PATH="${DIST_DIR}/${APP_NAME}-${NATIVE_ARCH}"
    compile_direct_arch "${NATIVE_ARCH}" "${BINARY_PATH}"
  fi
fi

echo "==> Generating Aqua AppIcon.icns..."
ICON_PATH="${DIST_DIR}/AppIcon.icns"
swift ${VFS_FLAGS[@]+"${VFS_FLAGS[@]}"} "${ROOT_DIR}/scripts/generate-icon.swift" "${ICON_PATH}"

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BINARY_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
cp "${ICON_PATH}" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
cp "${ROOT_DIR}/Config/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
printf "APPL????" > "${APP_BUNDLE}/Contents/PkgInfo"

# Stamp version into Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_BUNDLE}/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "${APP_BUNDLE}/Contents/Info.plist"

# Clean up temporary standalone binaries in dist/
rm -f "${DIST_DIR}/${APP_NAME}-universal" "${DIST_DIR}/${APP_NAME}-arm64" "${DIST_DIR}/${APP_NAME}-x86_64"

# Codesign: use Developer ID if CODESIGN_IDENTITY is set, otherwise ad-hoc sign
if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
  echo "==> Signing with Developer ID: ${CODESIGN_IDENTITY}..."
  codesign --force --deep --options runtime --timestamp \
    --entitlements "${ROOT_DIR}/Config/iFanPaste.entitlements" \
    --sign "${CODESIGN_IDENTITY}" \
    "${APP_BUNDLE}"
else
  echo "==> Ad-hoc signing ${APP_BUNDLE} (set CODESIGN_IDENTITY for Developer ID signing)..."
  codesign --force --deep --sign - "${APP_BUNDLE}"
fi

codesign --verify --deep --strict "${APP_BUNDLE}"
echo "==> Successfully built ${APP_BUNDLE}"
