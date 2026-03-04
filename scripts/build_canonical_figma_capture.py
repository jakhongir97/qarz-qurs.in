#!/usr/bin/env python3
import argparse
import csv
import shutil
from datetime import datetime, timezone
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_INVENTORY = ROOT_DIR / "docs" / "figma-screen-inventory.csv"
DEFAULT_SOURCE = ROOT_DIR / "output" / "figma" / "full-capture-distinct"
DEFAULT_OUTPUT_ROOT = ROOT_DIR / "output" / "figma" / "screenshots"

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

SKIP_NOTE = "intentionally skipped in canonical baseline capture"


def choose_source_dir(path: Path) -> Path:
    if not path.exists():
        raise FileNotFoundError(f"Source path not found: {path}")

    if any(path.glob("*.png")):
        return path

    candidates = [item for item in path.iterdir() if item.is_dir()]
    if not candidates:
        raise FileNotFoundError(f"No capture directories found under: {path}")

    return sorted(candidates)[-1]


def read_inventory(path: Path) -> list[dict]:
    if not path.exists():
        raise FileNotFoundError(f"Inventory not found: {path}")

    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        rows = []
        for row in reader:
            normalized = {col: (row.get(col, "") or "") for col in INVENTORY_COLUMNS}
            if normalized["id"].strip():
                rows.append(normalized)
    return rows


def append_skip_note(notes: str) -> str:
    clean = notes.strip()
    if SKIP_NOTE in clean:
        return clean
    if clean:
        return f"{clean}; {SKIP_NOTE}"
    return SKIP_NOTE


def write_inventory(path: Path, rows: list[dict]) -> None:
    with path.open("w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=INVENTORY_COLUMNS)
        writer.writeheader()
        writer.writerows(rows)


def write_manifest(path: Path, rows: list[dict]) -> None:
    with path.open("w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=MANIFEST_COLUMNS)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Build canonical Figma screenshot package from inventory + existing captures."
    )
    parser.add_argument(
        "--inventory",
        default=str(DEFAULT_INVENTORY),
        help="Path to figma-screen-inventory.csv",
    )
    parser.add_argument(
        "--source",
        default=str(DEFAULT_SOURCE),
        help="Directory with source screenshots (or parent directory with timestamp subfolders).",
    )
    parser.add_argument(
        "--output-root",
        default=str(DEFAULT_OUTPUT_ROOT),
        help="Root directory where canonical screenshots/<timestamp> is created.",
    )
    parser.add_argument(
        "--timestamp",
        default=datetime.now().strftime("%Y%m%d-%H%M%S"),
        help="Timestamp folder name under output root.",
    )
    parser.add_argument(
        "--no-annotate-inventory",
        action="store_true",
        help="Do not write skip notes back to inventory.",
    )
    args = parser.parse_args()

    inventory_path = Path(args.inventory).resolve()
    source_dir = choose_source_dir(Path(args.source).resolve())
    output_dir = Path(args.output_root).resolve() / args.timestamp
    output_dir.mkdir(parents=True, exist_ok=True)

    rows = read_inventory(inventory_path)
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    manifest_rows: list[dict] = []
    captured_count = 0
    skipped_count = 0

    for row in rows:
        capture_file = (row.get("capture_file", "") or "").strip()
        if not capture_file:
            capture_file = (
                f"{row['id']}-{(row['state'] or 'default').strip()}-{(row['theme'] or 'dark').strip()}.png"
            )
            row["capture_file"] = capture_file

        src_file = source_dir / capture_file
        dst_file = output_dir / capture_file
        status = "skipped"

        if src_file.exists():
            dst_file.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_file, dst_file)
            status = "captured"
            captured_count += 1
        else:
            skipped_count += 1
            row["notes"] = append_skip_note(row.get("notes", ""))

        manifest_rows.append(
            {
                "id": row["id"],
                "flow": row["flow"],
                "view_struct": row["view_struct"],
                "file_path": row["file_path"],
                "state": row["state"],
                "theme": row["theme"],
                "capture_file": capture_file,
                "status": status,
                "captured_at_utc": now_utc if status == "captured" else "",
            }
        )

    write_manifest(output_dir / "capture-manifest.csv", manifest_rows)

    if not args.no_annotate_inventory:
        write_inventory(inventory_path, rows)

    print(f"Inventory: {inventory_path}")
    print(f"Source screenshots: {source_dir}")
    print(f"Canonical output: {output_dir}")
    print(f"Captured rows: {captured_count}")
    print(f"Skipped rows: {skipped_count}")
    print(f"Manifest: {output_dir / 'capture-manifest.csv'}")


if __name__ == "__main__":
    main()
