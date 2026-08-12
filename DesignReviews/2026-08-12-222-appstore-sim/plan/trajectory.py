#!/usr/bin/env python3
"""Exact star-trajectory statistics for the road-to-5-stars plan.

Reads plan/<cohort>.json (per-persona projections mined from their own reviews),
integrity-joins against the sim TSVs, and prints phase-by-phase numbers.
Every number in the plan document comes from here.
"""
import csv
import glob
import json
import os
import statistics
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
COHORT_DIR = os.path.normpath(os.path.join(HERE, "..", "cohorts"))
PHASES = ["s_now", "s_p0", "s_p1", "s_p2"]
LABELS = {"s_now": "today (deploy gap live)", "s_p0": "Phase 0", "s_p1": "Phase 1", "s_p2": "Phase 2"}


def load():
    tsv = {}
    for p in sorted(glob.glob(os.path.join(COHORT_DIR, "*.tsv"))):
        with open(p, newline="", encoding="utf-8") as fh:
            for r in csv.DictReader([l for l in fh.read().splitlines() if l.strip()], delimiter="\t"):
                tsv[r["id"]] = r
    rows, problems = [], []
    for p in sorted(glob.glob(os.path.join(HERE, "*.json"))):
        cohort = os.path.basename(p)[:-5]
        try:
            data = json.load(open(p, encoding="utf-8"))
        except json.JSONDecodeError as e:
            problems.append(f"{cohort}: invalid JSON ({e})")
            continue
        for o in data:
            pid = o.get("id")
            if pid not in tsv:
                problems.append(f"{cohort}: unknown id {pid}")
                continue
            o["cohort"] = cohort
            for f in PHASES:
                v = o.get(f)
                if not isinstance(v, int) or not 1 <= v <= 5:
                    problems.append(f"{pid}: {f}={v!r}")
                    o[f] = None
            if o["s_now"] is not None and o["s_now"] != int(tsv[pid]["stars"]):
                problems.append(f"{pid}: s_now={o['s_now']} but TSV stars={tsv[pid]['stars']}")
            seq = [o.get(f) for f in ("s_p0", "s_p1", "s_p2")]
            if all(v is not None for v in seq) and not (seq[0] <= seq[1] <= seq[2]):
                problems.append(f"{pid}: non-monotonic phases {seq}")
            rows.append(o)
    return rows, tsv, problems


def mean(vals):
    vals = [v for v in vals if v is not None]
    return statistics.mean(vals) if vals else 0.0


def main():
    rows, tsv, problems = load()
    if problems:
        print(f"=== PROBLEMS ({len(problems)}) ===")
        for p in problems:
            print(" !", p)
    else:
        print("=== integrity: clean ===")
    print(f"personas: {len(rows)}")

    print(f"\n{'phase':<26}{'mean':>6}{'5★':>5}{'4★':>5}{'3★':>5}{'2★':>5}{'1★':>5}{'>=4':>6}")
    for f in PHASES:
        d = Counter(r[f] for r in rows if r[f] is not None)
        m = mean([r[f] for r in rows])
        ge4 = d.get(4, 0) + d.get(5, 0)
        print(f"{LABELS[f]:<26}{m:>6.2f}{d.get(5,0):>5}{d.get(4,0):>5}{d.get(3,0):>5}{d.get(2,0):>5}{d.get(1,0):>5}{100*ge4//len(rows):>5}%")

    print(f"\nper-cohort means:  now -> p0 -> p1 -> p2")
    by = defaultdict(list)
    for r in rows:
        by[r["cohort"]].append(r)
    for c in sorted(by, key=lambda c: -mean([r["s_p2"] for r in by[c]])):
        rs = by[c]
        print(f"  {c:<26}" + " -> ".join(f"{mean([r[f] for r in rs]):.2f}" for f in PHASES))

    for f in ("s_p0", "s_p1", "s_p2"):
        movers = sum(1 for r in rows if r[f] is not None and r["s_now"] is not None and r[f] > r["s_now"])
        print(f"\n{LABELS[f]}: {movers} personas above today", end="")
    print()

    print("\nbargains stated:", sum(1 for r in rows if r.get("bargain")))

    print("\nbinding walls (persona-weighted):")
    wc = Counter()
    for r in rows:
        for w in r.get("binding_walls") or []:
            wc[w] += 1
    for w, n in wc.most_common(18):
        print(f"  {w:<24}{n:>4}")

    # residual: who is still below 4 after Phase 2, and why
    resid = [r for r in rows if r["s_p2"] is not None and r["s_p2"] <= 3]
    print(f"\nresidual after Phase 2 (<=3★): {len(resid)} personas")
    rc = Counter()
    for r in resid:
        for w in r.get("binding_walls") or []:
            rc[w] += 1
    for w, n in rc.most_common(12):
        print(f"  {w:<24}{n:>4}")
    ones = [r["id"] for r in rows if r["s_p2"] == 1]
    print(f"still 1★ at Phase 2: {len(ones)} -> {ones[:10]}")

    # phase-1 vs phase-2 gap = the network's remaining price
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
