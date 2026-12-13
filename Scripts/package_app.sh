#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source local signing config if present (developer convenience).
# Note: for distribution we default to ad-hoc signing unless a proper
# "Developer ID Application" identity is provided.
if [[ -f "${SCRIPT_DIR}/signing.local" ]]; then
  source "${SCRIPT_DIR}/signing.local"
fi
PKG_DIR="${ROOT_DIR}/mac/OfficeCheckInApp"
APP_NAME="OfficeCheckIn"
DIST_DIR="${ROOT_DIR}/dist"
VERSION_FILE="${ROOT_DIR}/VERSION"
VERSION="$(tr -d '[:space:]' < "${VERSION_FILE}")"
if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "VERSION must be MAJOR.MINOR.PATCH, got '${VERSION}'"
  exit 1
fi
APP_DIR="${DIST_DIR}/${APP_NAME}.app"
MACOS_DIR="${APP_DIR}/Contents/MacOS"
RESOURCES_DIR="${APP_DIR}/Contents/Resources"
INFO_PLIST="${PKG_DIR}/AppInfo.plist"
ENTITLEMENTS="${PKG_DIR}/OfficeCheckIn.entitlements"
# Set your signing identity (run `security find-identity -v -p codesigning` to list)
SIGNING_IDENTITY="${SIGNING_IDENTITY:-}"

echo "Building ${APP_NAME} (release)..."
swift build -c release --package-path "${PKG_DIR}"

BIN_PATH="${PKG_DIR}/.build/release/${APP_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Build failed: ${BIN_PATH} not found"
  exit 1
fi

echo "Packaging .app..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"
cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
cp "${INFO_PLIST}" "${APP_DIR}/Contents/Info.plist"
# VERSION is the only source of the app version; stamp it into the bundle.
/usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string ${VERSION}" "${APP_DIR}/Contents/Info.plist"

if [[ -n "${SIGNING_IDENTITY}" ]]; then
  if [[ "${SIGNING_IDENTITY}" == *"Developer ID Application"* ]]; then
    echo "Codesigning with Developer ID + entitlements..."
    codesign --force --options runtime --entitlements "${ENTITLEMENTS}" --sign "${SIGNING_IDENTITY}" "${APP_DIR}"
  else
    echo "Warning: SIGNING_IDENTITY is not a Developer ID identity; using ad-hoc signing for distribution compatibility."
    codesign --force --deep --sign - "${APP_DIR}"
  fi
else
  echo "Ad-hoc signing (no SIGNING_IDENTITY set)..."
  codesign --force --deep --sign - "${APP_DIR}"
fi

echo "Zipping..."
mkdir -p "${DIST_DIR}"
ZIP_NAME="${APP_NAME}-${VERSION}.zip"
rm -f "${DIST_DIR}/${ZIP_NAME}"
(cd "${DIST_DIR}" && ditto -c -k --sequesterRsrc --keepParent "${APP_NAME}.app" "${ZIP_NAME}")

echo "Done: ${DIST_DIR}/${ZIP_NAME}"
