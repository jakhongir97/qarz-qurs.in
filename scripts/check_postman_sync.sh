#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
COLLECTION_PATH="${1:-}"
PAY_VIEW_MODEL_PATH="${ROOT_DIR}/Features/Payments/PayViewModel.swift"
PAY_DOMAIN_SUPPORT_PATH="${ROOT_DIR}/Features/Payments/PayDomainSupport.swift"

if [[ -z "${COLLECTION_PATH}" ]]; then
  echo "Usage: ${0} /absolute/path/to/Qarz-Qurs_All_Flows.postman_collection-2.json"
  exit 2
fi

if [[ ! -f "${COLLECTION_PATH}" ]]; then
  echo "Collection file not found: ${COLLECTION_PATH}"
  exit 2
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Missing required command: jq"
  exit 2
fi

if ! command -v rg >/dev/null 2>&1; then
  echo "Missing required command: rg"
  exit 2
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

POSTMAN_PATHS="${TMP_DIR}/postman_paths.txt"
IOS_PATHS="${TMP_DIR}/ios_paths.txt"

jq -r '.. | objects | select(has("request")) | (.request.url.raw // empty)' "${COLLECTION_PATH}" \
  | sed -E 's#\{\{base_url\}\}/api##; s#\{\{[^}]+\}\}#{}#g; s#\?.*$##' \
  | awk 'NF' \
  | sort -u > "${POSTMAN_PATHS}"

rg 'return "/' "${ROOT_DIR}/Core/APIEndpoints.swift" \
  | sed -E 's#.*return "([^"]+)".*#\1#; s#\\\([^)]*\)#{}#g; s#\?.*$##' \
  | awk 'NF' \
  | sort -u > "${IOS_PATHS}"

MISSING_PATHS="$(comm -23 "${POSTMAN_PATHS}" "${IOS_PATHS}")"
EXTRA_PATHS="$(comm -13 "${POSTMAN_PATHS}" "${IOS_PATHS}")"

if [[ -n "${MISSING_PATHS}" ]]; then
  echo "FAIL: Postman contains endpoints missing in iOS APIEndpoints:"
  echo "${MISSING_PATHS}"
  exit 1
fi

if ! rg -q 'response = try await apiClient\.request\(\.createPaymentIntent, method: "POST", body: request\)' "${PAY_VIEW_MODEL_PATH}"; then
  echo "FAIL: createExternalIntent does not call .createPaymentIntent."
  exit 1
fi

if ! rg -q 'if method == \.applePay && APIEndpoints\.useLegacyApplePayIntentEndpoint' "${PAY_VIEW_MODEL_PATH}"; then
  echo "FAIL: legacy Apple Pay fallback gate is missing."
  exit 1
fi

if ! rg -q 'ExternalIntentEndpointSupport\.statusEndpoint\(paymentId: intent\.id, method: method\)' "${PAY_VIEW_MODEL_PATH}"; then
  echo "FAIL: external intent status endpoint support is not used in PayViewModel."
  exit 1
fi

if ! rg -q 'static func statusEndpoint' "${PAY_DOMAIN_SUPPORT_PATH}"; then
  echo "FAIL: ExternalIntentEndpointSupport.statusEndpoint helper is missing."
  exit 1
fi

if ! rg -q '\.paymentIntent\(paymentId: paymentId\)' "${PAY_DOMAIN_SUPPORT_PATH}"; then
  echo "FAIL: external intent status is not routed to /payments/intents/{id}."
  exit 1
fi

if rg -q '\.applePayIntent\(paymentId: paymentId\)' "${PAY_DOMAIN_SUPPORT_PATH}"; then
  echo "FAIL: external intent status must not route to legacy /apple-pay/intents/{id}."
  exit 1
fi

if ! rg -q 'INFOPLIST_KEY_USE_LEGACY_APPLE_PAY_INTENT_ENDPOINT: NO' "${ROOT_DIR}/project.yml"; then
  echo "FAIL: legacy Apple Pay flag default is not NO in project.yml."
  exit 1
fi

POSTMAN_COUNT="$(wc -l < "${POSTMAN_PATHS}" | tr -d '[:space:]')"
IOS_COUNT="$(wc -l < "${IOS_PATHS}" | tr -d '[:space:]')"
EXTRA_COUNT="$(printf "%s\n" "${EXTRA_PATHS}" | awk 'NF' | wc -l | tr -d '[:space:]')"

echo "PASS: Postman sync check succeeded."
echo "Postman endpoint paths: ${POSTMAN_COUNT}"
echo "iOS endpoint paths: ${IOS_COUNT}"
echo "iOS-only extra paths (allowed): ${EXTRA_COUNT}"
