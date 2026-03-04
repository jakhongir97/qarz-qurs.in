#!/usr/bin/env python3
import argparse
import json
import re
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
DEFAULT_DESIGN_SYSTEM = ROOT_DIR / "Core" / "DesignSystem.swift"
DEFAULT_OUTPUT = ROOT_DIR / "output" / "figma" / "design-tokens.json"
UI_SOURCE_DIRS = [ROOT_DIR / "App", ROOT_DIR / "Core", ROOT_DIR / "Features"]

STRUCTS_TO_EXPORT = ["AppColors", "OnboardingColors", "AuthFlowPalette"]

HEX_RE = re.compile(r'Color\(hex:\s*"([0-9A-Fa-f]{6})"\)')
OPACITY_RE = re.compile(r"(Color\.(?:white|black))\.opacity\((\d*\.?\d+)\)")
QUALIFIED_REF_RE = re.compile(r"([A-Za-z_]\w*)\.([A-Za-z_]\w*)$")
LOCAL_REF_RE = re.compile(r"[A-Za-z_]\w*$")

STATIC_LET_RE = re.compile(
    r"(?:private\s+)?static\s+let\s+([A-Za-z_]\w*)\s*=\s*(.+?)(?=\n\s*(?:private\s+)?static\s+let\s+[A-Za-z_]\w*\s*=|$)",
    re.S,
)


def normalize_expr(expr: str) -> str:
    cleaned_lines: list[str] = []
    for line in expr.splitlines():
        code = line.split("//", 1)[0].strip()
        if code:
            cleaned_lines.append(code)
    return " ".join(" ".join(cleaned_lines).strip().rstrip(",").split())


def parse_struct_block(source: str, struct_name: str) -> str:
    marker = f"struct {struct_name}"
    start = source.find(marker)
    if start == -1:
        raise ValueError(f"Could not find {struct_name} in DesignSystem.swift")

    brace_start = source.find("{", start)
    if brace_start == -1:
        raise ValueError(f"Malformed struct {struct_name}: missing opening brace")

    depth = 0
    for idx in range(brace_start, len(source)):
        char = source[idx]
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return source[brace_start + 1:idx]

    raise ValueError(f"Malformed struct {struct_name}: missing closing brace")


def parse_constants(block: str) -> dict[str, str]:
    constants: dict[str, str] = {}
    for name, expr in STATIC_LET_RE.findall(block):
        constants[name] = normalize_expr(expr)
    return constants


def literal_color(expr: str) -> dict | None:
    direct = {
        "Color.black": {"kind": "solid", "hex": "#000000", "alpha": 1.0},
        "Color.white": {"kind": "solid", "hex": "#FFFFFF", "alpha": 1.0},
        "Color.clear": {"kind": "solid", "hex": "#000000", "alpha": 0.0},
    }
    if expr in direct:
        return direct[expr]

    hex_match = HEX_RE.fullmatch(expr)
    if hex_match:
        return {"kind": "solid", "hex": f"#{hex_match.group(1).upper()}", "alpha": 1.0}

    opacity_match = OPACITY_RE.fullmatch(expr)
    if opacity_match:
        base = opacity_match.group(1)
        alpha = float(opacity_match.group(2))
        base_hex = "#FFFFFF" if base.endswith("white") else "#000000"
        return {"kind": "solid", "hex": base_hex, "alpha": round(alpha, 4)}

    if "UIColor" in expr:
        return {"kind": "dynamic", "reason": "Trait-based UIColor bridge"}

    if expr.startswith("Color.primary"):
        return {"kind": "dynamic", "reason": "System semantic color"}

    return None


def resolve_constant(
    struct_name: str,
    constant_name: str,
    constants_by_struct: dict[str, dict[str, str]],
    memo: dict[tuple[str, str], dict],
    visiting: set[tuple[str, str]],
) -> dict:
    key = (struct_name, constant_name)
    if key in memo:
        return memo[key]

    if key in visiting:
        return {"kind": "unknown", "reason": "Cyclic reference"}

    struct_constants = constants_by_struct.get(struct_name, {})
    expr = struct_constants.get(constant_name)
    if expr is None:
        return {"kind": "unknown", "reason": "Missing constant"}

    visiting.add(key)
    resolved = resolve_expr(expr, struct_name, constants_by_struct, memo, visiting)
    visiting.remove(key)

    output = {"swift": expr, **resolved}
    memo[key] = output
    return output


def resolve_expr(
    expr: str,
    current_struct: str,
    constants_by_struct: dict[str, dict[str, str]],
    memo: dict[tuple[str, str], dict],
    visiting: set[tuple[str, str]],
) -> dict:
    literal = literal_color(expr)
    if literal is not None:
        return literal

    qualified_match = QUALIFIED_REF_RE.fullmatch(expr)
    if qualified_match:
        target_struct, target_name = qualified_match.groups()
        if target_struct in constants_by_struct:
            target = resolve_constant(target_struct, target_name, constants_by_struct, memo, visiting)
            result = {"kind": "alias", "reference": f"{target_struct}.{target_name}"}
            if "hex" in target:
                result["hex"] = target["hex"]
                result["alpha"] = target.get("alpha", 1.0)
            elif target.get("kind") == "dynamic":
                result["resolved_kind"] = "dynamic"
            return result

    local_match = LOCAL_REF_RE.fullmatch(expr)
    if local_match:
        target_name = local_match.group(0)
        if target_name in constants_by_struct.get(current_struct, {}):
            target = resolve_constant(current_struct, target_name, constants_by_struct, memo, visiting)
            result = {"kind": "alias", "reference": f"{current_struct}.{target_name}"}
            if "hex" in target:
                result["hex"] = target["hex"]
                result["alpha"] = target.get("alpha", 1.0)
            elif target.get("kind") == "dynamic":
                result["resolved_kind"] = "dynamic"
            return result

    return {"kind": "unknown", "reason": "Could not resolve expression"}


def format_numeric(value: str) -> int | float:
    number = float(value)
    if number.is_integer():
        return int(number)
    return round(number, 4)


def counter_to_sorted_entries(counter: Counter[str], value_key: str) -> list[dict]:
    entries = []
    for raw, count in counter.items():
        entries.append({value_key: format_numeric(raw), "count": count})
    entries.sort(key=lambda item: (-item["count"], item[value_key]))
    return entries


def collect_ui_metrics() -> dict:
    corner_radius_counter: Counter[str] = Counter()
    spacing_counter: Counter[str] = Counter()
    padding_counter: Counter[str] = Counter()
    font_counter: Counter[str] = Counter()

    corner_re = re.compile(r"cornerRadius:\s*(\d*\.?\d+)")
    spacing_re = re.compile(r"\bspacing:\s*(\d*\.?\d+)")
    padding_re = re.compile(
        r"\.padding\((?:\.(?:horizontal|vertical|top|bottom|leading|trailing)\s*,\s*)?(\d*\.?\d+)\)"
    )
    font_re = re.compile(r"\.font\(\.([A-Za-z_]\w*)(?:\(([^)]*)\))?\)")

    for source_dir in UI_SOURCE_DIRS:
        if not source_dir.exists():
            continue
        for swift_file in source_dir.rglob("*.swift"):
            text = swift_file.read_text()
            for value in corner_re.findall(text):
                corner_radius_counter[value] += 1
            for value in spacing_re.findall(text):
                spacing_counter[value] += 1
            for value in padding_re.findall(text):
                padding_counter[value] += 1
            for style, args in font_re.findall(text):
                signature = f".{style}({args.strip()})" if args.strip() else f".{style}"
                font_counter[signature] += 1

    font_entries = [{"style": style, "count": count} for style, count in font_counter.items()]
    font_entries.sort(key=lambda item: (-item["count"], item["style"]))

    return {
        "cornerRadiusValues": counter_to_sorted_entries(corner_radius_counter, "value"),
        "spacingValues": counter_to_sorted_entries(spacing_counter, "value"),
        "paddingValues": counter_to_sorted_entries(padding_counter, "value"),
        "fontStyles": font_entries,
    }


def build_tokens_payload(design_system_path: Path) -> dict:
    source = design_system_path.read_text()
    constants_by_struct: dict[str, dict[str, str]] = {}
    for struct_name in STRUCTS_TO_EXPORT:
        block = parse_struct_block(source, struct_name)
        constants_by_struct[struct_name] = parse_constants(block)

    memo: dict[tuple[str, str], dict] = {}
    colors_payload: dict[str, dict[str, dict]] = {}
    for struct_name, constants in constants_by_struct.items():
        struct_payload: dict[str, dict] = {}
        for constant_name in sorted(constants.keys()):
            struct_payload[constant_name] = resolve_constant(
                struct_name=struct_name,
                constant_name=constant_name,
                constants_by_struct=constants_by_struct,
                memo=memo,
                visiting=set(),
            )
        colors_payload[struct_name] = struct_payload

    return {
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source": str(design_system_path),
        "metricsSourceDirectories": [str(path) for path in UI_SOURCE_DIRS if path.exists()],
        "colors": colors_payload,
        "uiMetrics": collect_ui_metrics(),
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Export design tokens and common UI metrics for Figma handoff."
    )
    parser.add_argument(
        "--design-system",
        default=str(DEFAULT_DESIGN_SYSTEM),
        help="Path to the Swift design system file.",
    )
    parser.add_argument(
        "--output",
        default=str(DEFAULT_OUTPUT),
        help="Path to the JSON output file.",
    )
    args = parser.parse_args()

    design_system_path = Path(args.design_system).resolve()
    output_path = Path(args.output).resolve()

    if not design_system_path.exists():
        print(f"Design system file not found: {design_system_path}")
        sys.exit(2)

    payload = build_tokens_payload(design_system_path)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(payload, indent=2) + "\n")

    total_colors = sum(len(values) for values in payload["colors"].values())
    print(f"Wrote token export to: {output_path}")
    print(f"Color constants exported: {total_colors}")
    print(f"Corner radius values found: {len(payload['uiMetrics']['cornerRadiusValues'])}")
    print(f"Spacing values found: {len(payload['uiMetrics']['spacingValues'])}")
    print(f"Font style signatures found: {len(payload['uiMetrics']['fontStyles'])}")


if __name__ == "__main__":
    main()
