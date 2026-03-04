#!/usr/bin/env python3
import json
import subprocess
import sys
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parents[1]
PBXPROJ = PROJECT_DIR / "Qarz-Qurs.xcodeproj" / "project.pbxproj"
PROJECT_YML = PROJECT_DIR / "project.yml"
TARGET_NAME = "Qarz-Qurs"

KEYS = [
    "PRODUCT_BUNDLE_IDENTIFIER",
    "DEVELOPMENT_TEAM",
    "CODE_SIGN_STYLE",
    "CODE_SIGN_IDENTITY",
    "PROVISIONING_PROFILE_SPECIFIER",
    "MARKETING_VERSION",
    "CURRENT_PROJECT_VERSION",
    "INFOPLIST_KEY_CFBundleDisplayName",
    "INFOPLIST_KEY_UILaunchStoryboardName",
    "INFOPLIST_KEY_ITSAppUsesNonExemptEncryption",
    "ASSETCATALOG_COMPILER_APPICON_NAME",
    "IPHONEOS_DEPLOYMENT_TARGET",
]


def load_pbxproj_json() -> dict:
    if not PBXPROJ.exists():
        raise FileNotFoundError(f"Missing {PBXPROJ}")
    data = subprocess.check_output([
        "plutil",
        "-convert",
        "json",
        "-o",
        "-",
        "--",
        str(PBXPROJ),
    ])
    return json.loads(data)


def find_target_settings(obj: dict) -> dict:
    objects = obj.get("objects", {})
    target = None
    for v in objects.values():
        if v.get("isa") == "PBXNativeTarget" and v.get("name") == TARGET_NAME:
            target = v
            break
    if not target:
        raise RuntimeError(f"Target {TARGET_NAME} not found")

    config_list = objects.get(target.get("buildConfigurationList"), {})
    config_ids = config_list.get("buildConfigurations", [])

    # Prefer Debug, fallback to Release
    settings = {}
    for cfg_id in config_ids:
        cfg = objects.get(cfg_id, {})
        name = cfg.get("name")
        if name == "Debug":
            settings = cfg.get("buildSettings", {})
            break
    if not settings and config_ids:
        settings = objects.get(config_ids[0], {}).get("buildSettings", {})

    return settings


def format_yaml_value(value: str) -> str:
    if value is None:
        return ""
    s = str(value)

    # Preserve YES/NO for XcodeGen
    if s in {"YES", "NO"}:
        return s

    # Quote if contains dot, space, or special YAML chars
    special = set(' :#[]{}\",\'')
    if any(c in special for c in s) or "." in s or s.strip() != s:
        return f'"{s}"'

    return s


def update_project_yml(values: dict) -> None:
    lines = PROJECT_YML.read_text().splitlines()

    # Update deploymentTarget at target level
    if values.get("IPHONEOS_DEPLOYMENT_TARGET"):
        dep = format_yaml_value(values["IPHONEOS_DEPLOYMENT_TARGET"])
        for i, line in enumerate(lines):
            if line.strip().startswith("deploymentTarget:"):
                indent = line.split("deploymentTarget:")[0]
                lines[i] = f"{indent}deploymentTarget: {dep}"
                break

    # Locate base settings block
    base_line_idx = None
    base_indent = None
    for i, line in enumerate(lines):
        if line.rstrip().endswith("base:"):
            base_line_idx = i
            base_indent = len(line) - len(line.lstrip()) + 2  # entries are 2 spaces deeper
            break

    if base_line_idx is None or base_indent is None:
        raise RuntimeError("Could not find settings.base block in project.yml")

    # Build map for replacements
    replacements = {}
    for key in KEYS:
        if key in values:
            replacements[key] = format_yaml_value(values[key])

    # Track which keys were replaced
    replaced = {key: False for key in replacements}

    # Update existing keys
    for i in range(base_line_idx + 1, len(lines)):
        line = lines[i]
        if not line.strip():
            continue
        indent = len(line) - len(line.lstrip())
        if indent < base_indent:
            # left the base block
            insert_idx = i
            break
        stripped = line.strip()
        for key in list(replacements.keys()):
            if stripped.startswith(f"{key}:"):
                prefix = " " * base_indent
                lines[i] = f"{prefix}{key}: {replacements[key]}"
                replaced[key] = True
                break
    else:
        insert_idx = len(lines)

    # Insert missing keys at the end of base block
    missing = [k for k, v in replaced.items() if not v]
    if missing:
        prefix = " " * base_indent
        insertion = [f"{prefix}{k}: {replacements[k]}" for k in missing]
        lines[insert_idx:insert_idx] = insertion

    PROJECT_YML.write_text("\n".join(lines) + "\n")


def main() -> None:
    obj = load_pbxproj_json()
    settings = find_target_settings(obj)
    values = {k: settings.get(k) for k in KEYS if k in settings}
    if not values:
        print("No build settings found to sync.")
        return
    update_project_yml(values)
    print("Synced Xcode build settings into project.yml")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Error: {exc}")
        sys.exit(1)
