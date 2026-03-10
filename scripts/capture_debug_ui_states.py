#!/usr/bin/env python3
import argparse
import csv
import json
import subprocess
import time
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_INVENTORY = ROOT_DIR / "docs" / "figma-screen-inventory.csv"
DEFAULT_ROUTE_MAP = ROOT_DIR / "docs" / "ui-state-route-map.csv"
DEFAULT_OUTPUT_ROOT = ROOT_DIR / "output" / "figma" / "screenshots"
DEFAULT_BUNDLE_ID = "uz.qarz-qrus.in"
DEFAULT_APP_NAME = "Qarz-Qurs.app"
DEFAULT_LAUNCH_WAIT = 1.2

INVENTORY_COLUMNS = [
    "id",
    "flow",
    "view_struct",
    "file_path",
    "state",
    "theme",
    "capture_file",
    "notes",
]

MANIFEST_COLUMNS = [
    "id",
    "flow",
    "view_struct",
    "file_path",
    "state",
    "theme",
    "capture_file",
    "status",
    "captured_at_utc",
]

ROUTE_MAP_COLUMNS = [
    "id",
    "state",
    "theme",
    "route",
    "wait_seconds",
    "show_keyboard",
    "notes",
]


def run_command(command: list[str], check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, text=True, capture_output=True, check=check)


def inventory_key(row: dict) -> tuple[str, str, str]:
    return (
        row["id"].strip(),
        (row["state"].strip() or "default").lower(),
        (row["theme"].strip() or "dark").lower(),
    )


def load_inventory(path: Path) -> list[dict]:
    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        rows = []
        for row in reader:
            normalized = {column: (row.get(column, "") or "") for column in INVENTORY_COLUMNS}
            if normalized["id"].strip():
                rows.append(normalized)
        return rows


def load_route_map(path: Path) -> dict[tuple[str, str, str], dict]:
    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        route_rows: dict[tuple[str, str, str], dict] = {}
        for row in reader:
            normalized = {column: (row.get(column, "") or "") for column in ROUTE_MAP_COLUMNS}
            key = (
                normalized["id"].strip(),
                (normalized["state"].strip() or "default").lower(),
                (normalized["theme"].strip() or "dark").lower(),
            )
            if not key[0]:
                continue
            if key in route_rows:
                raise ValueError(f"Duplicate route mapping for inventory row: {key}")
            route_rows[key] = normalized
        return route_rows


def write_manifest(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=MANIFEST_COLUMNS)
        writer.writeheader()
        writer.writerows(rows)


def coerce_bool(value: str) -> bool | None:
    normalized = (value or "").strip().lower()
    if not normalized:
        return None
    if normalized in {"1", "true", "yes", "y", "on"}:
        return True
    if normalized in {"0", "false", "no", "n", "off"}:
        return False
    raise ValueError(f"Unsupported boolean value: {value}")


def load_devices() -> list[dict]:
    result = run_command(["xcrun", "simctl", "list", "devices", "-j"])
    data = json.loads(result.stdout)
    devices: list[dict] = []
    for runtime, runtime_devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        for device in runtime_devices:
            if not device.get("isAvailable", False):
                continue
            devices.append(
                {
                    "runtime": runtime,
                    "name": device["name"],
                    "udid": device["udid"],
                    "state": device["state"],
                }
            )
    return devices


def resolve_device(device_selector: str) -> str:
    devices = load_devices()
    if device_selector == "booted":
        booted_devices = [device for device in devices if device["state"] == "Booted"]
        if not booted_devices:
            raise SystemExit("No booted iOS Simulator found. Boot one first or pass --device.")
        return booted_devices[0]["udid"]

    for device in devices:
        if device["udid"] == device_selector:
            return device["udid"]

    matching_names = [device for device in devices if device["name"] == device_selector]
    if not matching_names:
        raise SystemExit(f"Simulator not found: {device_selector}")

    booted_match = next((device for device in matching_names if device["state"] == "Booted"), None)
    if booted_match:
        return booted_match["udid"]

    return matching_names[0]["udid"]


def ensure_booted(udid: str) -> None:
    boot_result = run_command(["xcrun", "simctl", "boot", udid], check=False)
    if boot_result.returncode not in (0, 149):
        raise SystemExit(boot_result.stderr.strip() or f"Failed to boot simulator {udid}")
    boot_status = run_command(["xcrun", "simctl", "bootstatus", udid, "-b"], check=False)
    if boot_status.returncode != 0:
        raise SystemExit(boot_status.stderr.strip() or f"Failed waiting for simulator {udid} to boot")


def apply_appearance(udid: str, appearance: str | None) -> None:
    if not appearance:
        return
    run_command(["xcrun", "simctl", "ui", udid, "appearance", appearance], check=False)


def apply_status_bar_override(udid: str) -> None:
    run_command(
        [
            "xcrun",
            "simctl",
            "status_bar",
            udid,
            "override",
            "--time",
            "9:41",
            "--dataNetwork",
            "wifi",
            "--wifiBars",
            "3",
            "--cellularBars",
            "4",
            "--batteryState",
            "charged",
            "--batteryLevel",
            "100",
        ],
        check=False,
    )


def read_device_default_bool(udid: str, domain: str, key: str) -> bool | None:
    result = run_command(
        ["xcrun", "simctl", "spawn", udid, "defaults", "read", domain, key],
        check=False,
    )
    if result.returncode != 0:
        return None
    return coerce_bool(result.stdout.strip())


def write_device_default_bool(udid: str, domain: str, key: str, value: bool) -> None:
    run_command(
        [
            "xcrun",
            "simctl",
            "spawn",
            udid,
            "defaults",
            "write",
            domain,
            key,
            "-bool",
            "true" if value else "false",
        ],
        check=True,
    )


def read_host_default_bool(domain: str, key: str) -> bool | None:
    result = run_command(["defaults", "read", domain, key], check=False)
    if result.returncode != 0:
        return None
    return coerce_bool(result.stdout.strip())


def write_host_default_bool(domain: str, key: str, value: bool) -> None:
    run_command(
        [
            "defaults",
            "write",
            domain,
            key,
            "-bool",
            "true" if value else "false",
        ],
        check=True,
    )


def find_latest_debug_app(app_name: str) -> Path | None:
    derived_data = Path.home() / "Library" / "Developer" / "Xcode" / "DerivedData"
    candidates = list(derived_data.glob(f"*/Build/Products/Debug-iphonesimulator/{app_name}"))
    if not candidates:
        return None
    return max(candidates, key=lambda item: item.stat().st_mtime)


def app_is_installed(udid: str, bundle_id: str) -> bool:
    result = run_command(
        ["xcrun", "simctl", "get_app_container", udid, bundle_id, "app"],
        check=False,
    )
    return result.returncode == 0


def ensure_app_available(
    udid: str,
    bundle_id: str,
    app_path: Path | None,
    skip_install: bool,
    dry_run: bool,
) -> None:
    if dry_run:
        return

    if app_path and not app_path.exists():
        raise SystemExit(f"App path not found: {app_path}")

    if app_path and not skip_install:
        install_result = run_command(
            ["xcrun", "simctl", "install", udid, str(app_path)],
            check=False,
        )
        if install_result.returncode != 0:
            raise SystemExit(install_result.stderr.strip() or f"Failed to install app: {app_path}")
        return

    if app_is_installed(udid, bundle_id):
        return

    raise SystemExit(
        "Debug app is not installed on the selected simulator. "
        "Build and run the Debug app once, or pass --app-path to a Debug-iphonesimulator build."
    )


def terminate_app(udid: str, bundle_id: str) -> None:
    run_command(["xcrun", "simctl", "terminate", udid, bundle_id], check=False)


def launch_route(udid: str, bundle_id: str, route: str) -> None:
    launch_result = run_command(
        ["xcrun", "simctl", "launch", udid, bundle_id, "-ui-state-debug", route],
        check=False,
    )
    if launch_result.returncode != 0:
        raise RuntimeError(launch_result.stderr.strip() or f"Failed to launch route: {route}")


def capture_screenshot(udid: str, target_file: Path) -> None:
    target_file.parent.mkdir(parents=True, exist_ok=True)
    screenshot_result = run_command(
        ["xcrun", "simctl", "io", udid, "screenshot", str(target_file)],
        check=False,
    )
    if screenshot_result.returncode != 0:
        raise RuntimeError(screenshot_result.stderr.strip() or f"Failed to capture screenshot: {target_file}")


def build_manifest_rows(
    inventory_rows: list[dict],
    route_rows: dict[tuple[str, str, str], dict],
    output_dir: Path,
    bundle_id: str,
    udid: str | None,
    launch_wait: float,
    selected_routes: set[str],
    dry_run: bool,
) -> list[dict]:
    manifest_rows: list[dict] = []
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    current_keyboard_pref: bool | None = None
    current_keyboard_minimization_pref: bool | None = None

    for row in inventory_rows:
        key = inventory_key(row)
        route_row = route_rows.get(key)
        status = "skipped"
        captured_at = ""

        if route_row and (not selected_routes or route_row["route"] in selected_routes):
            status = "planned" if dry_run else "failed"

            if not dry_run:
                desired_keyboard_pref = coerce_bool(route_row.get("show_keyboard", "") or "") or False
                if desired_keyboard_pref != current_keyboard_pref:
                    write_device_default_bool(
                        udid,
                        "com.apple.keyboard.preferences",
                        "HardwareKeyboardLastSeen",
                        not desired_keyboard_pref,
                    )
                    current_keyboard_pref = desired_keyboard_pref
                desired_keyboard_minimization = not desired_keyboard_pref
                if desired_keyboard_minimization != current_keyboard_minimization_pref:
                    write_device_default_bool(
                        udid,
                        "com.apple.keyboard.preferences",
                        "AutomaticMinimizationEnabled",
                        desired_keyboard_minimization,
                    )
                    current_keyboard_minimization_pref = desired_keyboard_minimization
                target_file = output_dir / row["capture_file"]
                terminate_app(udid, bundle_id)
                launch_route(udid, bundle_id, route_row["route"])
                wait_seconds = float(route_row["wait_seconds"] or launch_wait)
                time.sleep(wait_seconds)
                capture_screenshot(udid, target_file)
                status = "captured"
                captured_at = now_utc

        manifest_rows.append(
            {
                "id": row["id"],
                "flow": row["flow"],
                "view_struct": row["view_struct"],
                "file_path": row["file_path"],
                "state": row["state"],
                "theme": row["theme"],
                "capture_file": row["capture_file"],
                "status": status,
                "captured_at_utc": captured_at,
            }
        )

    return manifest_rows


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Capture seeded debug UI states into the canonical Figma inventory manifest format."
    )
    parser.add_argument("--inventory", default=str(DEFAULT_INVENTORY), help="Path to figma-screen-inventory.csv")
    parser.add_argument("--route-map", default=str(DEFAULT_ROUTE_MAP), help="Path to ui-state-route-map.csv")
    parser.add_argument(
        "--output-dir",
        default=str(DEFAULT_OUTPUT_ROOT / datetime.now().strftime("%Y%m%d-%H%M%S-debug-routes")),
        help="Directory for screenshots + capture-manifest.csv",
    )
    parser.add_argument("--device", default="booted", help="Simulator UDID, exact device name, or 'booted'")
    parser.add_argument("--bundle-id", default=DEFAULT_BUNDLE_ID, help="App bundle identifier")
    parser.add_argument("--app-path", help="Optional path to a Debug-iphonesimulator .app bundle")
    parser.add_argument("--skip-install", action="store_true", help="Do not install the app before capturing")
    parser.add_argument("--launch-wait", type=float, default=DEFAULT_LAUNCH_WAIT, help="Fallback wait after launch")
    parser.add_argument(
        "--route",
        action="append",
        default=[],
        help="Capture only the specified route id. Repeat to include multiple routes.",
    )
    parser.add_argument("--dry-run", action="store_true", help="Print the planned mapped rows and write a manifest")
    parser.add_argument(
        "--appearance",
        choices=["dark", "light", "none"],
        default="dark",
        help="Simulator appearance override before capture",
    )
    parser.add_argument(
        "--no-status-bar-override",
        action="store_true",
        help="Do not override the simulator status bar to a stable snapshot state",
    )
    args = parser.parse_args()

    inventory_path = Path(args.inventory).resolve()
    route_map_path = Path(args.route_map).resolve()
    output_dir = Path(args.output_dir).resolve()

    if not inventory_path.exists():
        raise SystemExit(f"Inventory file not found: {inventory_path}")
    if not route_map_path.exists():
        raise SystemExit(f"Route map file not found: {route_map_path}")

    inventory_rows = load_inventory(inventory_path)
    route_rows = load_route_map(route_map_path)
    selected_routes = set(args.route)
    mapped_rows = [row for row in inventory_rows if inventory_key(row) in route_rows]
    selected_mapped_rows = [
        row for row in mapped_rows if not selected_routes or route_rows[inventory_key(row)]["route"] in selected_routes
    ]

    app_path = Path(args.app_path).resolve() if args.app_path else find_latest_debug_app(DEFAULT_APP_NAME)
    udid: str | None = None

    if selected_mapped_rows and not args.dry_run:
        udid = resolve_device(args.device)
        ensure_booted(udid)
        apply_appearance(udid, None if args.appearance == "none" else args.appearance)
        if not args.no_status_bar_override:
            apply_status_bar_override(udid)
        ensure_app_available(udid, args.bundle_id, app_path, args.skip_install, args.dry_run)
        requires_software_keyboard = any(
            coerce_bool(route_rows[inventory_key(row)].get("show_keyboard", "") or "") is True
            for row in selected_mapped_rows
        )
        original_host_connect_hardware_keyboard = read_host_default_bool(
            "com.apple.iphonesimulator",
            "ConnectHardwareKeyboard",
        )
        original_keyboard_pref = read_device_default_bool(
            udid,
            "com.apple.keyboard.preferences",
            "HardwareKeyboardLastSeen",
        )
        original_keyboard_minimization_pref = read_device_default_bool(
            udid,
            "com.apple.keyboard.preferences",
            "AutomaticMinimizationEnabled",
        )
        if requires_software_keyboard:
            write_host_default_bool("com.apple.iphonesimulator", "ConnectHardwareKeyboard", False)
    else:
        original_host_connect_hardware_keyboard = None
        original_keyboard_pref = None
        original_keyboard_minimization_pref = None

    try:
        manifest_rows = build_manifest_rows(
            inventory_rows=inventory_rows,
            route_rows=route_rows,
            output_dir=output_dir,
            bundle_id=args.bundle_id,
            udid=udid,
            launch_wait=args.launch_wait,
            selected_routes=selected_routes,
            dry_run=args.dry_run,
        )
    finally:
        if udid and not args.dry_run:
            if original_keyboard_pref is not None:
                write_device_default_bool(
                    udid,
                    "com.apple.keyboard.preferences",
                    "HardwareKeyboardLastSeen",
                    original_keyboard_pref,
                )
            if original_keyboard_minimization_pref is not None:
                write_device_default_bool(
                    udid,
                    "com.apple.keyboard.preferences",
                    "AutomaticMinimizationEnabled",
                    original_keyboard_minimization_pref,
                )
        if original_host_connect_hardware_keyboard is not None and not args.dry_run:
            write_host_default_bool(
                "com.apple.iphonesimulator",
                "ConnectHardwareKeyboard",
                original_host_connect_hardware_keyboard,
            )
    write_manifest(output_dir / "capture-manifest.csv", manifest_rows)

    status_counts = Counter(row["status"] for row in manifest_rows)

    print(f"Inventory: {inventory_path}")
    print(f"Route map: {route_map_path}")
    print(f"Output: {output_dir}")
    print(f"Mapped inventory rows: {len(mapped_rows)} / {len(inventory_rows)}")
    print(f"Selected mapped rows: {len(selected_mapped_rows)}")
    if app_path:
        print(f"Debug app: {app_path}")
    elif not args.dry_run:
        print("Debug app: not auto-detected, using installed app")
    if udid:
        print(f"Simulator UDID: {udid}")
    print("Status counts:")
    for status in sorted(status_counts):
        print(f"  {status}: {status_counts[status]}")

    if args.dry_run and selected_mapped_rows:
        print("")
        print("Planned captures:")
        for row in selected_mapped_rows:
            route = route_rows[inventory_key(row)]["route"]
            print(f"  {route:<24} -> {row['capture_file']}")


if __name__ == "__main__":
    main()
