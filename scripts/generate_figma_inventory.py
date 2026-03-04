#!/usr/bin/env python3
import argparse
import csv
import re
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
FEATURES_DIR = ROOT_DIR / "Features"
DEFAULT_OUTPUT = ROOT_DIR / "docs" / "figma-screen-inventory.csv"

VIEW_RE = re.compile(r"^\s*struct\s+([A-Za-z_]\w*View)\s*:\s*View\b", re.M)

COLUMNS = [
    "id",
    "flow",
    "view_struct",
    "file_path",
    "state",
    "theme",
    "capture_file",
    "notes",
]


def camel_to_kebab(name: str) -> str:
    first = re.sub(r"(.)([A-Z][a-z]+)", r"\1-\2", name)
    second = re.sub(r"([a-z0-9])([A-Z])", r"\1-\2", first)
    return second.lower()


def discover_view_rows() -> list[dict]:
    rows: list[dict] = []

    for swift_file in sorted(FEATURES_DIR.rglob("*.swift")):
        text = swift_file.read_text()
        flow = swift_file.parent.name.lower()
        file_path = str(swift_file.relative_to(ROOT_DIR))

        for match in VIEW_RE.finditer(text):
            view_struct = match.group(1)
            view_name = view_struct[:-4] if view_struct.endswith("View") else view_struct
            view_slug = camel_to_kebab(view_name)
            row_id = f"{flow}-{view_slug}"
            rows.append(
                {
                    "id": row_id,
                    "flow": flow,
                    "view_struct": view_struct,
                    "file_path": file_path,
                    "state": "default",
                    "theme": "dark",
                    "capture_file": f"{row_id}.png",
                    "notes": "",
                }
            )

    rows.sort(key=lambda row: (row["flow"], row["view_struct"], row["file_path"]))
    return rows


def load_existing_rows(path: Path) -> dict[str, list[dict]]:
    if not path.exists():
        return {}

    existing: dict[str, list[dict]] = {}
    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        for row in reader:
            row_id = row.get("id", "").strip()
            if not row_id:
                continue
            existing.setdefault(row_id, []).append(
                {column: row.get(column, "") for column in COLUMNS}
            )
    return existing


def merge_rows(discovered: list[dict], existing: dict[str, list[dict]]) -> list[dict]:
    merged: list[dict] = []
    for row in discovered:
        existing_variants = existing.get(row["id"], [])
        if not existing_variants:
            merged.append(row)
            continue

        for existing_row in existing_variants:
            merged_row = row.copy()
            for column in COLUMNS:
                if existing_row.get(column, "").strip():
                    merged_row[column] = existing_row[column].strip()

            if not merged_row["capture_file"].strip():
                state_slug = merged_row["state"].strip() or "default"
                theme_slug = merged_row["theme"].strip() or "dark"
                merged_row["capture_file"] = f"{row['id']}-{state_slug}-{theme_slug}.png"

            merged.append(merged_row)

    merged.sort(key=lambda item: (item["flow"], item["id"], item["state"], item["theme"]))
    return merged


def write_rows(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Generate or refresh a Figma screen inventory from SwiftUI view files."
    )
    parser.add_argument(
        "--output",
        default=str(DEFAULT_OUTPUT),
        help="Path to the inventory CSV.",
    )
    args = parser.parse_args()

    output_path = Path(args.output).resolve()
    discovered_rows = discover_view_rows()
    existing_rows = load_existing_rows(output_path)
    merged_rows = merge_rows(discovered_rows, existing_rows)
    write_rows(output_path, merged_rows)

    print(f"Wrote inventory: {output_path}")
    print(f"Detected views: {len(discovered_rows)}")
    preserved_rows_count = sum(
        len(existing_rows.get(row["id"], []))
        for row in discovered_rows
    )
    print(f"Preserved existing rows: {preserved_rows_count}")


if __name__ == "__main__":
    main()
