#!/usr/bin/env python3
import argparse
import csv
from collections import Counter
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_INVENTORY = ROOT_DIR / "docs" / "figma-screen-inventory.csv"
DEFAULT_MANIFEST = ROOT_DIR / "output" / "figma" / "screenshots" / "20260304-181840" / "capture-manifest.csv"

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


def load_csv(path: Path, columns: list[str]) -> list[dict]:
    if not path.exists():
        raise FileNotFoundError(f"CSV file not found: {path}")

    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        rows = []
        for row in reader:
            normalized = {column: (row.get(column, "") or "") for column in columns}
            if normalized["id"].strip():
                rows.append(normalized)
        return rows


def inventory_key(row: dict) -> tuple[str, str, str]:
    return (
        row["id"].strip(),
        (row["state"].strip() or "default").lower(),
        (row["theme"].strip() or "dark").lower(),
    )


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Verify Figma capture coverage against the screen inventory."
    )
    parser.add_argument(
        "--inventory",
        default=str(DEFAULT_INVENTORY),
        help="Path to figma-screen-inventory.csv",
    )
    parser.add_argument(
        "--manifest",
        default=str(DEFAULT_MANIFEST),
        help="Path to capture-manifest.csv",
    )
    parser.add_argument(
        "--fail-on-missing",
        action="store_true",
        help="Exit with non-zero status if any inventory row is not captured.",
    )
    parser.add_argument(
        "--show-missing",
        type=int,
        default=20,
        help="Number of non-captured rows to print.",
    )
    args = parser.parse_args()

    inventory_rows = load_csv(Path(args.inventory).resolve(), INVENTORY_COLUMNS)
    manifest_rows = load_csv(Path(args.manifest).resolve(), MANIFEST_COLUMNS)

    manifest_by_key = {inventory_key(row): row for row in manifest_rows}

    status_counter: Counter[str] = Counter()
    missing_rows: list[dict] = []

    for inventory_row in inventory_rows:
        key = inventory_key(inventory_row)
        manifest_row = manifest_by_key.get(key)
        status = (manifest_row or {}).get("status", "").strip().lower() or "missing"
        status_counter[status] += 1
        if status != "captured":
            missing_rows.append(
                {
                    "id": inventory_row["id"],
                    "state": inventory_row["state"] or "default",
                    "theme": inventory_row["theme"] or "dark",
                    "status": status,
                    "capture_file": inventory_row["capture_file"],
                }
            )

    print(f"Inventory rows: {len(inventory_rows)}")
    print(f"Manifest rows: {len(manifest_rows)}")
    print("Status counts:")
    for status in sorted(status_counter):
        print(f"  {status}: {status_counter[status]}")

    if missing_rows:
        print("")
        print(f"Non-captured rows: {len(missing_rows)}")
        for row in missing_rows[: max(args.show_missing, 0)]:
            print(
                f"  {row['id']} [{row['state']} | {row['theme']}]"
                f" -> {row['status']} ({row['capture_file']})"
            )

    if args.fail_on_missing and missing_rows:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
