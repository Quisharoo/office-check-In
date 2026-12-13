#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="OfficeCheckIn"
VERSION_FILE="${ROOT_DIR}/VERSION"
VERSION="$(tr -d '[:space:]' < "${VERSION_FILE}")"
TAG="v${VERSION}"
DIST_DIR="${ROOT_DIR}/dist"
ZIP_NAME="${APP_NAME}-${VERSION}.zip"
ZIP_PATH="${DIST_DIR}/${ZIP_NAME}"

# A published tag must never move: installed casks point at its zip and checksum.
if git -C "${ROOT_DIR}" rev-parse -q --verify "refs/tags/${TAG}" >/dev/null \
  || git -C "${ROOT_DIR}" ls-remote --exit-code --tags origin "refs/tags/${TAG}" >/dev/null; then
  echo "Tag ${TAG} already exists. Bump VERSION for a new release; refusing to move an existing tag."
  exit 1
fi

echo "Packaging app..."
"${ROOT_DIR}/Scripts/package_app.sh"

if [[ ! -f "${ZIP_PATH}" ]]; then
  echo "Missing artifact: ${ZIP_PATH}"
  exit 1
fi

SHA256="$(shasum -a 256 "${ZIP_PATH}" | awk '{print $1}')"
echo "SHA256: ${SHA256}"

echo "Writing Homebrew cask (local template updated)..."
cat > "${ROOT_DIR}/Casks/office-check-in.rb" <<EOF
cask "office-check-in" do
  version "${VERSION}"
  sha256 "${SHA256}"

  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  url "https://github.com/Quisharoo/office-check-In/releases/download/v${VERSION}/${ZIP_NAME}"
  name "Office Check-In"
  desc "Mac menubar app for office attendance tracking"
  homepage "https://github.com/Quisharoo/office-check-In"

  app "${APP_NAME}.app"
end
EOF

echo "Creating GitHub release..."
git tag "${TAG}"
git push origin "refs/tags/${TAG}"

gh release create "${TAG}" "${ZIP_PATH}" \
  --title "Office Check-In ${VERSION}" \
  --notes "macOS menubar app release"

echo "Release complete: ${TAG}"
