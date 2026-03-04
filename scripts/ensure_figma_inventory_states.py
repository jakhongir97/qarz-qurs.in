#!/usr/bin/env python3
import argparse
import csv
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_INVENTORY = ROOT_DIR / "docs" / "figma-screen-inventory.csv"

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

REQUIRED_STATES = [
    "default",
    "loading",
    "empty",
    "error",
    "modal",
    "keyboard",
    "success",
    "failure",
    "pending",
]


def load_rows(path: Path) -> list[dict]:
    if not path.exists():
        return []

    with path.open(newline="") as csv_file:
        reader = csv.DictReader(csv_file)
        rows = []
        for row in reader:
            normalized = {column: (row.get(column, "") or "") for column in COLUMNS}
            if normalized["id"].strip():
                rows.append(normalized)
        return rows


def canonical_capture_file(row_id: str, state: str, theme: str) -> str:
    return f"{row_id}-{state}-{theme}.png"


def ensure_states(rows: list[dict], required_states: list[str]) -> list[dict]:
    if not rows:
        return []

    grouped: dict[str, list[dict]] = {}
    for row in rows:
        grouped.setdefault(row["id"], []).append(row)

    output: list[dict] = []
    for row_id, variants in grouped.items():
        base = variants[0].copy()
        existing_keys = {
            (
                row["state"].strip() or "default",
                row["theme"].strip() or "dark",
            ): row
            for row in variants
        }

        theme = (base["theme"].strip() or "dark").lower()

        for state in required_states:
            key = (state, theme)
            if key in existing_keys:
                row = existing_keys[key].copy()
                if not row["capture_file"].strip():
                    row["capture_file"] = canonical_capture_file(row_id, state, theme)
                output.append(row)
                continue

            generated = base.copy()
            generated["state"] = state
            generated["theme"] = theme
            generated["capture_file"] = canonical_capture_file(row_id, state, theme)
            existing_note = generated["notes"].strip()
            auto_note = "auto-generated state variant"
            generated["notes"] = f"{existing_note}; {auto_note}" if existing_note else auto_note
            output.append(generated)

    output.sort(key=lambda item: (item["flow"], item["id"], item["state"], item["theme"]))
    return output


def write_rows(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Ensure required capture states exist for every Figma inventory row."
    )
    parser.add_argument(
        "--inventory",
        default=str(DEFAULT_INVENTORY),
        help="Path to figma-screen-inventory.csv",
    )
    args = parser.parse_args()

    inventory_path = Path(args.inventory).resolve()
    rows = load_rows(inventory_path)
    ensured = ensure_states(rows, REQUIRED_STATES)
    write_rows(inventory_path, ensured)

    print(f"Updated inventory: {inventory_path}")
    print(f"Rows before: {len(rows)}")
    print(f"Rows after: {len(ensured)}")
    print(f"Required states: {', '.join(REQUIRED_STATES)}")


if __name__ == "__main__":
    main()
