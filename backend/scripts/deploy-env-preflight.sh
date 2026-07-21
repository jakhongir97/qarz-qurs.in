#!/usr/bin/env bash

set -euo pipefail

env_value() {
  local name="$1"
  local file="$2"
  sed -n "s/^${name}=//p" "$file" | tail -n 1
}

fail() {
  echo "$1" >&2
  exit 1
}

normalize_secret() {
  local value="$1"
  if [ ${#value} -ge 2 ]; then
    local first="${value:0:1}"
    local last="${value: -1}"
    if { [ "$first" = '"' ] && [ "$last" = '"' ]; } \
      || { [ "$first" = "'" ] && [ "$last" = "'" ]; }; then
      value="${value:1:${#value}-2}"
    fi
  fi
  printf '%s' "$value"
}

secret_material() {
  local value="$1"
  case "$value" in
    base64:*)
      local encoded="${value#base64:}"
      if [ -z "$encoded" ] \
        || [ $(( ${#encoded} % 4 )) -ne 0 ] \
        || [[ ! "$encoded" =~ ^[A-Za-z0-9+/]+={0,2}$ ]]; then
        return 1
      fi
      printf '%s' "$encoded" | base64 --decode
      ;;
    *) printf '%s' "$value" ;;
  esac
}

secret_length() {
  secret_material "$1" | wc -c | tr -d '[:space:]'
}

secret_digest() {
  secret_material "$1" | sha256sum | cut -d ' ' -f 1
}

normalized_env_value() {
  normalize_secret "$(env_value "$1" "$2")"
}

require_env_value() {
  local file="$1"
  local name="$2"
  local expected="$3"
  local actual
  actual="$(normalized_env_value "$name" "$file")"

  if [ "$actual" != "$expected" ]; then
    fail "$name must be exactly '$expected' for production deployments."
  fi
}

require_non_empty_env_value() {
  local file="$1"
  local name="$2"

  if [ -z "$(normalized_env_value "$name" "$file")" ]; then
    fail "$name must be configured for production deployments."
  fi
}

require_empty_env_value() {
  local file="$1"
  local name="$2"

  if [ -n "$(normalized_env_value "$name" "$file")" ]; then
    fail "$name must be empty for production deployments."
  fi
}

https_url_host() {
  local value="$1"
  local authority
  authority="${value#https://}"
  authority="${authority%%/*}"
  authority="${authority%%\?*}"
  authority="${authority%%\#*}"
  printf '%s' "${authority%%:*}"
}

require_https_url_value() {
  local name="$1"
  local value="$2"
  local authority

  case "$value" in
    https://*) ;;
    *) fail "$name must be a non-empty HTTPS URL." ;;
  esac

  case "$value" in
    *[[:space:]]*|*\"*|*\'*|*\\*|*\`*|*\$*)
      fail "$name contains characters that are not allowed in a deployment URL."
      ;;
  esac

  authority="${value#https://}"
  authority="${authority%%/*}"
  authority="${authority%%\?*}"
  authority="${authority%%\#*}"
  if [ -z "$authority" ] || [[ "$authority" == *"@"* ]] \
    || [[ ! "$authority" =~ ^[A-Za-z0-9.-]+(:[0-9]{1,5})?$ ]]; then
    fail "$name must contain a valid HTTPS host and optional port."
  fi
}

require_https_origin_value() {
  local name="$1"
  local value="$2"
  local remainder
  require_https_url_value "$name" "$value"
  remainder="${value#https://}"
  remainder="${remainder%/}"

  case "$remainder" in
    */*|*\?*|*\#*) fail "$name must be an HTTPS origin without a path, query, or fragment." ;;
  esac
}

require_https_env_value() {
  local file="$1"
  local name="$2"
  require_https_url_value "$name" "$(normalized_env_value "$name" "$file")"
}

require_domain_value() {
  local name="$1"
  local value="$2"

  if [ ${#value} -gt 253 ] \
    || [[ ! "$value" =~ ^([A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]; then
    fail "$name must be a concrete fully qualified domain name."
  fi
}

require_contact_email() {
  local file="$1"
  local email
  local domain
  email="$(normalized_env_value PRIVACY_CONTACT_EMAIL "$file")"

  if [[ ! "$email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$ ]]; then
    fail 'PRIVACY_CONTACT_EMAIL must be a valid production contact email address.'
  fi

  domain="$(printf '%s' "${email##*@}" | tr '[:upper:]' '[:lower:]')"
  case "$domain" in
    example.com|example.org|example.net|*.example.com|*.example.org|*.example.net|invalid|*.invalid|localhost|*.localhost|test|*.test)
      fail 'PRIVACY_CONTACT_EMAIL must not use a placeholder or reserved domain.'
      ;;
  esac
}

require_restrictive_proxies() {
  local file="$1"
  local raw
  local proxy
  local -a proxies
  raw="$(normalized_env_value TRUSTED_PROXIES "$file")"

  if [ -z "$raw" ]; then
    fail 'TRUSTED_PROXIES must contain explicit proxy IP addresses or CIDRs for production deployments.'
  fi

  IFS=',' read -r -a proxies <<< "$raw"
  for proxy in "${proxies[@]}"; do
    proxy="$(printf '%s' "$proxy" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [ -z "$proxy" ] || [ "$proxy" = '*' ] || [[ "$proxy" == */0 ]] \
      || [[ ! "$proxy" =~ ^[0-9A-Fa-f:.]+(/[0-9]{1,3})?$ ]]; then
      fail 'TRUSTED_PROXIES must use explicit, non-catch-all IP addresses or CIDRs.'
    fi
  done
}

validate_production_environment() {
  local file="$1"
  local public_url="$2"
  local public_url_required="$3"
  local app_url
  local admin_domain
  local admin_url
  local optional_domain

  require_env_value "$file" APP_ENV production
  require_env_value "$file" APP_DEBUG false
  require_env_value "$file" MYID_DRIVER myid
  require_env_value "$file" MYID_ENVIRONMENT production
  require_env_value "$file" MYID_BASE_URL https://api.myid.uz
  require_env_value "$file" MYID_LOG_RESPONSES false
  require_non_empty_env_value "$file" MYID_CLIENT_ID
  require_non_empty_env_value "$file" MYID_CLIENT_SECRET
  require_non_empty_env_value "$file" MYID_CLIENT_HASH_ID
  require_non_empty_env_value "$file" MYID_CLIENT_HASH
  require_env_value "$file" SESSION_ENCRYPT true
  require_env_value "$file" SESSION_SECURE_COOKIE true
  require_contact_email "$file"
  require_empty_env_value "$file" AUTH_OTP_FIXED_CODE
  require_empty_env_value "$file" AUTH_OTP_FIXED_CODE_PHONES

  require_https_env_value "$file" APP_URL
  require_https_env_value "$file" ADMIN_URL
  require_https_env_value "$file" AUTH_OTP_DELIVERY_URL

  admin_domain="$(normalized_env_value ADMIN_DOMAIN "$file")"
  require_domain_value ADMIN_DOMAIN "$admin_domain"
  admin_url="$(normalized_env_value ADMIN_URL "$file")"
  if [ "$(https_url_host "$admin_url")" != "$admin_domain" ]; then
    fail 'ADMIN_URL must use the configured ADMIN_DOMAIN.'
  fi

  for optional_domain in LOG_VIEWER_DOMAIN HORIZON_DOMAIN; do
    if [ -n "$(normalized_env_value "$optional_domain" "$file")" ]; then
      require_domain_value "$optional_domain" "$(normalized_env_value "$optional_domain" "$file")"
    fi
  done

  require_restrictive_proxies "$file"

  if [ "$public_url_required" -eq 1 ] && [ -z "$public_url" ]; then
    fail '--public-url is required for a production deployment preflight.'
  fi

  if [ -n "$public_url" ]; then
    require_https_origin_value DEPLOY_PUBLIC_URL "$public_url"
    app_url="$(normalized_env_value APP_URL "$file")"
    if [ "${app_url%/}" != "${public_url%/}" ]; then
      fail 'DEPLOY_PUBLIC_URL must match APP_URL for production deployments.'
    fi
  fi
}

self_test() {
  local raw_key='01234567890123456789012345678901'
  local other_key='abcdefghijklmnopqrstuvwxyzABCDEF'
  local encoded_key
  local override
  local test_number=0
  self_test_dir="$(mktemp -d)"
  trap 'rm -rf -- "$self_test_dir"' EXIT
  encoded_key="base64:$(printf '%s' "$raw_key" | base64 | tr -d '\n')"

  printf 'APP_KEY=%s\nIDENTITY_LOOKUP_KEY=%s\n' "$raw_key" "$raw_key" > "$self_test_dir/current.env"
  printf 'APP_KEY=%s\nIDENTITY_LOOKUP_KEY=%s\n' "$encoded_key" "$encoded_key" > "$self_test_dir/equivalent.env"
  bash "${BASH_SOURCE[0]}" "$self_test_dir/equivalent.env" "$self_test_dir/current.env"

  printf 'APP_KEY=\nIDENTITY_LOOKUP_KEY=\n' > "$self_test_dir/inherited.env"
  bash "${BASH_SOURCE[0]}" "$self_test_dir/inherited.env" "$self_test_dir/current.env"
  [ "$(normalize_secret "$(env_value APP_KEY "$self_test_dir/inherited.env")")" = "$raw_key" ]
  [ "$(normalize_secret "$(env_value IDENTITY_LOOKUP_KEY "$self_test_dir/inherited.env")")" = "$raw_key" ]

  printf 'APP_KEY=%s\nIDENTITY_LOOKUP_KEY=%s\n' "$other_key" "$raw_key" > "$self_test_dir/drift.env"
  if bash "${BASH_SOURCE[0]}" "$self_test_dir/drift.env" "$self_test_dir/current.env" >/dev/null 2>&1; then
    echo 'Self-test failed: APP_KEY drift was accepted.' >&2
    return 1
  fi

  printf 'APP_KEY=%s\nIDENTITY_LOOKUP_KEY=%s\n' "$raw_key" "$other_key" > "$self_test_dir/identity-drift.env"
  if bash "${BASH_SOURCE[0]}" "$self_test_dir/identity-drift.env" "$self_test_dir/current.env" >/dev/null 2>&1; then
    echo 'Self-test failed: IDENTITY_LOOKUP_KEY drift was accepted.' >&2
    return 1
  fi

  printf 'APP_KEY=base64:not-valid-@@\nIDENTITY_LOOKUP_KEY=%s\n' "$raw_key" > "$self_test_dir/invalid.env"
  if bash "${BASH_SOURCE[0]}" "$self_test_dir/invalid.env" >/dev/null 2>&1; then
    echo 'Self-test failed: invalid base64 key material was accepted.' >&2
    return 1
  fi

  printf 'APP_KEY=%s\nIDENTITY_LOOKUP_KEY=too-short\n' "$raw_key" > "$self_test_dir/short.env"
  if bash "${BASH_SOURCE[0]}" "$self_test_dir/short.env" >/dev/null 2>&1; then
    echo 'Self-test failed: a short identity key was accepted.' >&2
    return 1
  fi

  printf '%s\n' \
    "APP_KEY=$raw_key" \
    "IDENTITY_LOOKUP_KEY=$raw_key" \
    'APP_ENV=production' \
    'APP_DEBUG=false' \
    'APP_URL=https://api.example.com' \
    'ADMIN_DOMAIN=admin.example.com' \
    'ADMIN_URL=https://admin.example.com/admin' \
    'TRUSTED_PROXIES=10.0.0.10/32,2001:db8::10/128' \
    'SESSION_ENCRYPT=true' \
    'SESSION_SECURE_COOKIE=true' \
    'PRIVACY_CONTACT_EMAIL=privacy@qarz-qurs.uz' \
    'LOG_VIEWER_DOMAIN=logs.example.com' \
    'HORIZON_DOMAIN=jobs.example.com' \
    'MYID_DRIVER=myid' \
    'MYID_ENVIRONMENT=production' \
    'MYID_BASE_URL=https://api.myid.uz' \
    'MYID_CLIENT_ID=self-test-client-id' \
    'MYID_CLIENT_SECRET=self-test-client-secret' \
    'MYID_CLIENT_HASH_ID=self-test-client-hash-id' \
    'MYID_CLIENT_HASH=self-test-client-hash' \
    'MYID_LOG_RESPONSES=false' \
    'AUTH_OTP_FIXED_CODE=' \
    'AUTH_OTP_FIXED_CODE_PHONES=' \
    'AUTH_OTP_DELIVERY_URL=https://sms.example.com/send' \
    > "$self_test_dir/production.env"

  bash "${BASH_SOURCE[0]}" --production --public-url https://api.example.com \
    "$self_test_dir/production.env"
  bash "${BASH_SOURCE[0]}" "$self_test_dir/production.env"

  for override in \
    'APP_ENV=local' \
    'APP_DEBUG=true' \
    'APP_URL=http://api.example.com' \
    'ADMIN_DOMAIN=' \
    'ADMIN_URL=http://admin.example.com/admin' \
    'TRUSTED_PROXIES=*' \
    'TRUSTED_PROXIES=0.0.0.0/0' \
    'SESSION_ENCRYPT=false' \
    'SESSION_SECURE_COOKIE=false' \
    'PRIVACY_CONTACT_EMAIL=' \
    'PRIVACY_CONTACT_EMAIL=privacy@example.com' \
    'PRIVACY_CONTACT_EMAIL=not-an-email' \
    'MYID_DRIVER=null' \
    'MYID_ENVIRONMENT=debug' \
    'MYID_BASE_URL=https://api.devmyid.uz' \
    'MYID_BASE_URL=http://api.myid.uz' \
    'MYID_CLIENT_ID=' \
    'MYID_CLIENT_SECRET=' \
    'MYID_CLIENT_HASH_ID=' \
    'MYID_CLIENT_HASH=' \
    'MYID_LOG_RESPONSES=true' \
    'AUTH_OTP_FIXED_CODE=111111' \
    'AUTH_OTP_FIXED_CODE_PHONES=998900000000' \
    'AUTH_OTP_DELIVERY_URL=http://sms.example.com/send'; do
    test_number=$((test_number + 1))
    cp "$self_test_dir/production.env" "$self_test_dir/unsafe-$test_number.env"
    printf '%s\n' "$override" >> "$self_test_dir/unsafe-$test_number.env"
    if bash "${BASH_SOURCE[0]}" --production --public-url https://api.example.com \
      "$self_test_dir/unsafe-$test_number.env" >/dev/null 2>&1; then
      echo "Self-test failed: unsafe production override '$override' was accepted." >&2
      return 1
    fi
  done

  if bash "${BASH_SOURCE[0]}" --production --public-url https://other.example.com \
    "$self_test_dir/production.env" >/dev/null 2>&1; then
    echo 'Self-test failed: a public URL that differs from APP_URL was accepted.' >&2
    return 1
  fi

  if bash "${BASH_SOURCE[0]}" --production --public-url https://api.example.com/backend \
    "$self_test_dir/production.env" >/dev/null 2>&1; then
    echo 'Self-test failed: a public URL with a path was accepted.' >&2
    return 1
  fi

  echo 'Deploy environment preflight self-test passed.'
}

if [ "${1:-}" = '--self-test' ]; then
  self_test
  exit
fi

production_required=0
public_url=''
while [ $# -gt 0 ]; do
  case "$1" in
    --production)
      production_required=1
      shift
      ;;
    --public-url)
      if [ $# -lt 2 ]; then
        echo 'The --public-url option requires a value.' >&2
        exit 2
      fi
      public_url="$2"
      shift 2
      ;;
    --)
      shift
      break
      ;;
    --*)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
    *) break ;;
  esac
done

candidate_file="${1:-}"
current_file="${2:-}"
if [ -z "$candidate_file" ] || [ ! -f "$candidate_file" ] || [ $# -gt 2 ]; then
  echo 'Usage: deploy-env-preflight.sh [--production] [--public-url URL] <candidate-env> [current-env]' >&2
  exit 2
fi

if [ -n "$public_url" ]; then
  require_https_origin_value DEPLOY_PUBLIC_URL "$public_url"
fi

chmod 600 "$candidate_file"

old_app_key_raw=''
old_identity_lookup_key_raw=''
if [ -n "$current_file" ] && [ -f "$current_file" ]; then
  old_app_key_raw="$(env_value APP_KEY "$current_file")"
  old_identity_lookup_key_raw="$(env_value IDENTITY_LOOKUP_KEY "$current_file")"
fi

old_app_key="$(normalize_secret "$old_app_key_raw")"
old_identity_lookup_key="$(normalize_secret "$old_identity_lookup_key_raw")"
app_key="$(normalize_secret "$(env_value APP_KEY "$candidate_file")")"
identity_lookup_key="$(normalize_secret "$(env_value IDENTITY_LOOKUP_KEY "$candidate_file")")"

if [ -z "$app_key" ] && [ -n "$old_app_key" ]; then
  printf '\nAPP_KEY=%s\n' "$old_app_key_raw" >> "$candidate_file"
  app_key="$old_app_key"
fi

if [ -z "$identity_lookup_key" ] && [ -n "$old_identity_lookup_key" ]; then
  printf '\nIDENTITY_LOOKUP_KEY=%s\n' "$old_identity_lookup_key_raw" >> "$candidate_file"
  identity_lookup_key="$old_identity_lookup_key"
fi

if ! app_key_bytes="$(secret_length "$app_key" 2>/dev/null)" \
  || [ "$app_key_bytes" -ne 32 ]; then
  echo 'APP_KEY must contain exactly 32 bytes of key material (raw or base64 encoded).' >&2
  exit 1
fi

if ! identity_lookup_key_bytes="$(secret_length "$identity_lookup_key" 2>/dev/null)" \
  || [ "$identity_lookup_key_bytes" -lt 32 ]; then
  echo 'IDENTITY_LOOKUP_KEY must contain at least 32 bytes of key material (raw or base64 encoded).' >&2
  exit 1
fi

if [ -n "$old_app_key" ]; then
  if ! old_app_key_bytes="$(secret_length "$old_app_key" 2>/dev/null)" \
    || [ "$old_app_key_bytes" -ne 32 ]; then
    echo 'The deployed APP_KEY is invalid; restore the stable key before deploying.' >&2
    exit 1
  fi
  if [ "$(secret_digest "$old_app_key")" != "$(secret_digest "$app_key")" ]; then
    echo 'APP_KEY drift rejected. Use a coordinated key-rotation procedure instead of a routine deploy.' >&2
    exit 1
  fi
fi

if [ -n "$old_identity_lookup_key" ]; then
  if ! old_identity_lookup_key_bytes="$(secret_length "$old_identity_lookup_key" 2>/dev/null)" \
    || [ "$old_identity_lookup_key_bytes" -lt 32 ]; then
    echo 'The deployed IDENTITY_LOOKUP_KEY is invalid; restore the stable key before deploying.' >&2
    exit 1
  fi
  if [ "$(secret_digest "$old_identity_lookup_key")" != "$(secret_digest "$identity_lookup_key")" ]; then
    echo 'IDENTITY_LOOKUP_KEY drift rejected. Rebuild PINFL hashes through a coordinated migration before rotation.' >&2
    exit 1
  fi
fi

candidate_environment="$(normalized_env_value APP_ENV "$candidate_file")"
if [ "$production_required" -eq 1 ] || [ "$candidate_environment" = 'production' ]; then
  validate_production_environment \
    "$candidate_file" \
    "$public_url" \
    "$production_required"
fi
