#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_SRC="${REPO_ROOT}/macos/dist/FretPulse.app"
APP_DST="/Applications/FretPulse.app"

if [ ! -d "${APP_SRC}" ]; then
  "${SCRIPT_DIR}/build.sh"
fi

echo "==> Installing FretPulse.app to ${APP_DST}..."
rm -rf "${APP_DST}"
cp -R "${APP_SRC}" "${APP_DST}"
xattr -cr "${APP_DST}" 2>/dev/null || true

echo "==> FretPulse installed at ${APP_DST}!"
