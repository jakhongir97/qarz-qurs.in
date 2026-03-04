#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

INVENTORY_PATH="${1:-${ROOT_DIR}/docs/figma-screen-inventory.csv}"
OUTPUT_DIR="${2:-${ROOT_DIR}/output/figma/screenshots/$(date +%Y%m%d-%H%M%S)}"
SIM_DEVICE="${SIM_DEVICE:-booted}"
CAPTURE_MODE="${CAPTURE_MODE:-interactive}"

if [[ ! -f "${INVENTORY_PATH}" ]]; then
    echo "Inventory file not found: ${INVENTORY_PATH}"
    exit 2
fi

if ! command -v xcrun >/dev/null 2>&1; then
    echo "xcrun is required (Xcode command line tools)."
    exit 2
fi

if [[ "${SIM_DEVICE}" == "booted" ]]; then
    if ! xcrun simctl list devices | grep -q "(Booted)"; then
        echo "No booted iOS Simulator found."
        echo "Boot a simulator first, then rerun."
        exit 2
    fi
fi

mkdir -p "${OUTPUT_DIR}"
MANIFEST_PATH="${OUTPUT_DIR}/capture-manifest.csv"

csv_escape() {
    local value="${1:-}"
    value="${value//\"/\"\"}"
    printf '"%s"' "${value}"
}

write_manifest_row() {
    local fields=("$@")
    local row=""
    local first=1
    for field in "${fields[@]}"; do
        if [[ ${first} -eq 0 ]]; then
            row+=","
        fi
        row+="$(csv_escape "${field}")"
        first=0
    done
    printf "%s\n" "${row}" >> "${MANIFEST_PATH}"
}

TOTAL_ROWS="$(awk -F, 'NR > 1 && $1 !~ /^#/ && $1 != "" {count++} END {print count + 0}' "${INVENTORY_PATH}")"
INDEX=0

write_manifest_row \
    "id" \
    "flow" \
    "view_struct" \
    "file_path" \
    "state" \
    "theme" \
    "capture_file" \
    "status" \
    "captured_at_utc"

echo "Inventory: ${INVENTORY_PATH}"
echo "Output: ${OUTPUT_DIR}"
echo "Screens to process: ${TOTAL_ROWS}"
echo "Capture mode: ${CAPTURE_MODE}"

exec 3< "${INVENTORY_PATH}"
while IFS=, read -r id flow view_struct file_path state theme capture_file notes <&3; do
    if [[ "${id}" == "id" || -z "${id}" || "${id}" =~ ^# ]]; then
        continue
    fi

    INDEX=$((INDEX + 1))
    capture_file="${capture_file:-${id}.png}"
    target_file="${OUTPUT_DIR}/${capture_file}"
    mkdir -p "$(dirname "${target_file}")"

    echo ""
    echo "[${INDEX}/${TOTAL_ROWS}] ${flow} :: ${view_struct} [${state} | ${theme}]"
    echo "Source: ${file_path}"
    if [[ "${CAPTURE_MODE}" == "auto" ]]; then
        action="capture"
        echo "Auto mode: capturing without prompt."
    elif [[ -t 0 ]]; then
        read -r -p "Press Enter to capture, 's' to skip, or 'q' to quit: " action
    else
        action="s"
        echo "No interactive terminal detected. Auto-skipping."
    fi

    case "${action}" in
        q|Q)
            write_manifest_row \
                "${id}" "${flow}" "${view_struct}" "${file_path}" "${state}" "${theme}" "${capture_file}" "quit" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            echo "Capture stopped."
            break
            ;;
        s|S)
            write_manifest_row \
                "${id}" "${flow}" "${view_struct}" "${file_path}" "${state}" "${theme}" "${capture_file}" "skipped" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            continue
            ;;
        *)
            if xcrun simctl io "${SIM_DEVICE}" screenshot "${target_file}" >/dev/null; then
                echo "Captured: ${target_file}"
                write_manifest_row \
                    "${id}" "${flow}" "${view_struct}" "${file_path}" "${state}" "${theme}" "${capture_file}" "captured" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            else
                echo "Failed: ${target_file}"
                write_manifest_row \
                    "${id}" "${flow}" "${view_struct}" "${file_path}" "${state}" "${theme}" "${capture_file}" "failed" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            fi
            ;;
    esac
done

exec 3<&-

CAPTURED_COUNT="$(awk -F, 'NR > 1 && $8 ~ /captured/ {count++} END {print count + 0}' "${MANIFEST_PATH}")"
SKIPPED_COUNT="$(awk -F, 'NR > 1 && $8 ~ /skipped/ {count++} END {print count + 0}' "${MANIFEST_PATH}")"
FAILED_COUNT="$(awk -F, 'NR > 1 && $8 ~ /failed/ {count++} END {print count + 0}' "${MANIFEST_PATH}")"

echo ""
echo "Capture summary:"
echo "Captured: ${CAPTURED_COUNT}"
echo "Skipped: ${SKIPPED_COUNT}"
echo "Failed: ${FAILED_COUNT}"
echo "Manifest: ${MANIFEST_PATH}"
