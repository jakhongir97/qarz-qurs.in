#!/usr/bin/env python3
"""Capture all DebugUIStateRoute showcase screens from the booted iOS simulator."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import subprocess
import sys
import time
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "Features" / "Profile" / "DebugUIStateCatalog.swift"
DEFAULT_BUNDLE_ID = "uz.qarz-qrus.in"


def run(command: list[str], *, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        command,
        cwd=ROOT,
        check=check,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )


def booted_simulator_id() -> str:
    result = run(["xcrun", "simctl", "list", "devices", "booted", "--json"])
    payload = json.loads(result.stdout)
    for devices in payload.get("devices", {}).values():
        for device in devices:
            if device.get("state") == "Booted" and device.get("isAvailable", True):
                return device["udid"]
    raise RuntimeError("No booted iOS simulator found.")


def showcase_routes() -> list[str]:
    text = CATALOG.read_text()
    block_match = re.search(
        r"static var showcaseRoutes:[^{]+\{\s*\[([\s\S]*?)\]\s*\}",
        text,
    )
    if block_match is None:
        raise RuntimeError("Could not find DebugUIStateRoute.showcaseRoutes.")

    routes: list[str] = ["catalog"]
    for case_match in re.finditer(r"\.([A-Za-z0-9_]+)", block_match.group(1)):
        case_name = case_match.group(1)
        raw_match = re.search(
            rf"case\s+{re.escape(case_name)}\s*=\s*\"([^\"]+)\"",
            text,
        )
        if raw_match is not None:
            routes.append(raw_match.group(1))
    return routes


def stable_wait(route: str, base_delay: float) -> float:
    if any(token in route for token in ("keyboard", "modal", "pending", "loading")):
        return max(base_delay, 1.8)
    return base_delay


def write_manifest(output_dir: Path, routes: list[str], appearance: str) -> None:
    lines = [
        "# Qarz-Qurs UI State Screenshots",
        "",
        f"- Captured: {dt.datetime.now().isoformat(timespec='seconds')}",
        f"- Appearance: {appearance}",
        f"- Count: {len(routes)}",
        "",
    ]
    for index, route in enumerate(routes, start=1):
        filename = f"{index:03d}-{route}.png"
        lines.extend(
            [
                f"## {index:03d} {route}",
                "",
                f"![{route}](./{filename})",
                "",
            ]
        )
    (output_dir / "README.md").write_text("\n".join(lines))


def write_html_index(output_dir: Path, routes: list[str], appearance: str) -> None:
    cards = []
    for index, route in enumerate(routes, start=1):
        filename = f"{index:03d}-{route}.png"
        cards.append(
            f"""
            <article class="card">
                <a href="{filename}">
                    <img src="{filename}" alt="{route}" loading="lazy">
                </a>
                <div class="meta">
                    <strong>{index:03d}</strong>
                    <span>{route}</span>
                </div>
            </article>
            """
        )

    html = f"""<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Qarz-Qurs UI State Screenshots</title>
    <style>
        :root {{
            color-scheme: light;
            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", Helvetica, Arial, sans-serif;
            background: #f3f4f6;
            color: #111;
        }}
        body {{
            margin: 0;
            padding: 28px;
        }}
        header {{
            max-width: 1100px;
            margin: 0 auto 24px;
        }}
        h1 {{
            margin: 0 0 8px;
            font-size: 28px;
            line-height: 1.1;
        }}
        p {{
            margin: 0;
            color: #626975;
            font-size: 14px;
        }}
        .grid {{
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
            gap: 18px;
            max-width: 1600px;
            margin: 0 auto;
        }}
        .card {{
            background: white;
            border: 1px solid #dde1e7;
            border-radius: 18px;
            overflow: hidden;
            box-shadow: 0 3px 12px rgba(0, 0, 0, 0.04);
        }}
        img {{
            display: block;
            width: 100%;
            height: auto;
            background: #eceef1;
        }}
        .meta {{
            display: flex;
            gap: 8px;
            align-items: baseline;
            padding: 10px 12px 12px;
            font-size: 13px;
        }}
        .meta strong {{
            font-variant-numeric: tabular-nums;
        }}
        .meta span {{
            color: #626975;
            overflow-wrap: anywhere;
        }}
    </style>
</head>
<body>
    <header>
        <h1>Qarz-Qurs UI State Screenshots</h1>
        <p>{len(routes)} screenshots · {appearance} appearance · generated for design review</p>
    </header>
    <main class="grid">
        {''.join(cards)}
    </main>
</body>
</html>
"""
    (output_dir / "index.html").write_text(html)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", default=DEFAULT_BUNDLE_ID)
    parser.add_argument("--device-id")
    parser.add_argument("--appearance", choices=("light", "dark"), default="light")
    parser.add_argument("--settle-delay", type=float, default=1.2)
    parser.add_argument("--routes", nargs="+", help="Optional route subset to capture in the given order.")
    parser.add_argument(
        "--output-dir",
        default=str(ROOT / "DesignScreenshots" / dt.datetime.now().strftime("%Y-%m-%d-ui-state-catalog")),
    )
    args = parser.parse_args()

    device_id = args.device_id or booted_simulator_id()
    routes = args.routes or showcase_routes()
    output_dir = Path(args.output_dir).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)

    run(["xcrun", "simctl", "ui", device_id, "appearance", args.appearance], check=False)

    failures: list[tuple[str, str]] = []
    for index, route in enumerate(routes, start=1):
        filename = output_dir / f"{index:03d}-{route}.png"
        launch = run(
            [
                "xcrun",
                "simctl",
                "launch",
                "--terminate-running-process",
                device_id,
                args.bundle_id,
                "-ui-state-debug",
                route,
            ],
            check=False,
        )
        if launch.returncode != 0:
            failures.append((route, launch.stderr.strip() or launch.stdout.strip()))
            continue

        time.sleep(stable_wait(route, args.settle_delay))
        shot = run(
            [
                "xcrun",
                "simctl",
                "io",
                device_id,
                "screenshot",
                "--type=png",
                str(filename),
            ],
            check=False,
        )
        if shot.returncode != 0:
            failures.append((route, shot.stderr.strip() or shot.stdout.strip()))
            continue
        print(f"{index:03d}/{len(routes)} {route} -> {filename}", flush=True)

    write_manifest(output_dir, routes, args.appearance)
    write_html_index(output_dir, routes, args.appearance)

    if failures:
        print("\nFailures:", file=sys.stderr)
        for route, message in failures:
            print(f"- {route}: {message}", file=sys.stderr)
        return 1

    print(f"\nCaptured {len(routes)} screenshots in {output_dir}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
