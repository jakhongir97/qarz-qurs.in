#!/bin/sh

set -u

if [ "${ACTION:-}" != "install" ] || [ "${CONFIGURATION:-}" != "Release" ]; then
  exit 0
fi

framework_binary="${BUILT_PRODUCTS_DIR:-}/MyIdSDK.framework/MyIdSDK"

if [ ! -f "$framework_binary" ] && [ -n "${TARGET_BUILD_DIR:-}" ] && [ -n "${FRAMEWORKS_FOLDER_PATH:-}" ]; then
  embedded_binary="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/MyIdSDK.framework/MyIdSDK"
  if [ -f "$embedded_binary" ]; then
    framework_binary="$embedded_binary"
  fi
fi

if [ ! -f "$framework_binary" ]; then
  echo "warning: MyIdSDK.framework binary was not found; skipping dSYM generation"
  exit 0
fi

if [ -z "${DWARF_DSYM_FOLDER_PATH:-}" ]; then
  echo "warning: DWARF_DSYM_FOLDER_PATH is empty; skipping MyIdSDK dSYM generation"
  exit 0
fi

dsym_path="$DWARF_DSYM_FOLDER_PATH/MyIdSDK.framework.dSYM"

mkdir -p "$DWARF_DSYM_FOLDER_PATH"
rm -rf "$dsym_path"

dsym_output="$(xcrun dsymutil "$framework_binary" -o "$dsym_path" 2>&1)"
dsym_status=$?

if [ "$dsym_status" -ne 0 ]; then
  echo "warning: Failed to generate MyIdSDK.framework.dSYM: $dsym_output"
  exit 0
fi

if [ ! -f "$dsym_path/Contents/Resources/DWARF/MyIdSDK" ]; then
  echo "warning: Failed to generate MyIdSDK.framework.dSYM"
  exit 0
fi

xcrun dwarfdump --uuid "$dsym_path"
