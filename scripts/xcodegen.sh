#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
PBXPROJ_PATH="${ROOT_DIR}/Qarz-Qurs.xcodeproj/project.pbxproj"

if [ -f "${PBXPROJ_PATH}" ]; then
    "${ROOT_DIR}/scripts/sync_xcode_settings.py"
else
    echo "Skipping Xcode settings sync: ${PBXPROJ_PATH} not found."
fi

cd "${ROOT_DIR}"

xcodegen --spec "${ROOT_DIR}/project.yml"
