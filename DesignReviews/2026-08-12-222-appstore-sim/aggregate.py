#!/usr/bin/env python3
"""Aggregate the 2026-08-12 App Store rate-and-review simulation into exact statistics.

Every number in the report comes from here, not from a model's arithmetic.
Joins each persona against the 2026-07-31 run's TSVs to verify panel integrity
(prior_month_stars must match the July month_stars exactly, id by id).

Run:  python3 aggregate.py
"""
import csv
import glob
import os
import statistics
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
NEW_DIR = os.path.join(HERE, "cohorts")
JULY_DIR = os.path.normpath(os.path.join(HERE, "..", "2026-07-31-222-persona-sim", "cohorts"))

HEADER = [
    "id", "name", "age", "gender", "region", "occupation", "income_uzs_month",
    "device", "ios", "language", "scenario", "counterparties_installed",
    "counterparties_needed", "myid_status", "prior_month_stars", "stars",
    "review_day", "would_post", "review_locale", "top_frictions",
    "review_title_en", "review_body_en",
]
INT_FIELDS = ["age", "counterparties_installed", "counterparties_needed",
              "prior_month_stars", "stars", "review_day"]
LOCALES = {"uz-Latn", "uz-Cyrl", "ru", "en"}


def load_new():
    rows, problems = [], []
    for path in sorted(glob.glob(os.path.join(NEW_DIR, "*.tsv"))):
        cohort = os.path.basename(path)[:-4]
        with open(path, newline="", encoding="utf-8") as fh:
            lines = [ln for ln in fh.read().splitlines() if ln.strip()]
        if not lines:
            problems.append(f"{cohort}: empty file")
            continue
        if lines[0].split("\t") != HEADER:
            missing = set(HEADER) - set(lines[0].split("\t"))
            extra = set(lines[0].split("\t")) - set(HEADER)
            problems.append(f"{cohort}: header mismatch missing={sorted(missing)} extra={sorted(extra)}")
        reader = csv.DictReader(lines, delimiter="\t")
        for i, r in enumerate(reader, start=2):
            r = {k: (v.strip() if isinstance(v, str) else v) for k, v in r.items() if k}
            r["cohort"] = cohort
            bad = [f for f in HEADER if not r.get(f)]
            if bad:
                problems.append(f"{cohort} line {i} ({r.get('id')}): empty {bad}")
            for f in INT_FIELDS:
                try:
                    r[f] = int(str(r.get(f, "")).strip())
                except (TypeError, ValueError):
                    problems.append(f"{cohort} line {i} ({r.get('id')}): {f}={r.get(f)!r} not an int")
                    r[f] = None
            if r["stars"] is not None and not 1 <= r["stars"] <= 5:
                problems.append(f"{cohort} line {i}: stars={r['stars']} out of range")
            if r["review_day"] is not None and not 1 <= r["review_day"] <= 28:
                problems.append(f"{cohort} line {i}: review_day={r['review_day']} out of range")
            if r.get("would_post") not in ("yes", "no"):
                problems.append(f"{cohort} line {i}: would_post={r.get('would_post')!r}")
            if r.get("review_locale") not in LOCALES:
                problems.append(f"{cohort} line {i}: review_locale={r.get('review_locale')!r}")
            rows.append(r)
    return rows, problems


def load_july():
    """id -> (week_stars, month_stars, counterparties_installed, counterparties_needed)"""
    out = {}
    for path in sorted(glob.glob(os.path.join(JULY_DIR, "*.tsv"))):
        with open(path, newline="", encoding="utf-8") as fh:
            lines = [ln for ln in fh.read().splitlines() if ln.strip()]
        for r in csv.DictReader(lines, delimiter="\t"):
            try:
                out[r["id"].strip()] = (
                    int(r["week_stars"]), int(r["month_stars"]),
                    int(r["counterparties_installed"]), int(r["counterparties_needed"]),
                )
            except (KeyError, ValueError, TypeError):
                pass
    return out


def integrity(rows, july, problems):
    seen = set()
    for r in rows:
        pid = r["id"]
        if pid in seen:
            problems.append(f"duplicate persona id {pid}")
        seen.add(pid)
        if pid not in july:
            problems.append(f"{pid}: not in the July panel (invented persona?)")
            continue
        wk, mo, inst, need = july[pid]
        if r["prior_month_stars"] is not None and r["prior_month_stars"] != mo:
            problems.append(f"{pid}: prior_month_stars={r['prior_month_stars']} but July month_stars={mo}")
        if r["counterparties_needed"] is not None and r["counterparties_needed"] != need:
            problems.append(f"{pid}: counterparties_needed {r['counterparties_needed']} != July {need}")
        if (r["counterparties_installed"] is not None and abs(r["counterparties_installed"] - inst) > 1
                and r["stars"] is not None):
            problems.append(f"{pid}: counterparties_installed moved {inst} -> {r['counterparties_installed']} (>±1)")
    missing = set(july) - seen
    if missing:
        problems.append(f"{len(missing)} July personas absent: {sorted(missing)[:6]}...")


def dist(rows):
    c = Counter(r["stars"] for r in rows if r.get("stars"))
    return {s: c.get(s, 0) for s in (5, 4, 3, 2, 1)}


def mean(vals):
    vals = [v for v in vals if v is not None]
    return statistics.mean(vals) if vals else 0.0


def bar(d, total, width=15):
    return {s: "█" * max(1, round(width * n / total)) if n else "" for s, n in d.items()} if total else {}


def fmt_dist(rows, label):
    d = dist(rows)
    n = len(rows)
    print(f"\n{label}  (n={n}, mean {mean([r['stars'] for r in rows]):.2f}, "
          f"median {statistics.median([r['stars'] for r in rows if r['stars'] is not None]):.1f})")
    b = bar(d, n)
    for s in (5, 4, 3, 2, 1):
        print(f"  {s}★  {d[s]:4d}  {100.0*d[s]/n:5.1f}%  {b.get(s,'')}")


def main():
    rows, problems = load_new()
    july = load_july()
    integrity(rows, july, problems)
    if problems:
        print(f"=== INTEGRITY PROBLEMS ({len(problems)}) ===")
        for p in problems:
            print(" !", p)
    else:
        print("=== integrity: clean ===")
    print(f"\npersonas: {len(rows)}   july panel: {len(july)}")

    fmt_dist(rows, "ALL 222 — the panel's true rating")
    posted = [r for r in rows if r.get("would_post") == "yes"]
    fmt_dist(posted, "POSTED ONLY — what the App Store listing would show")

    print(f"\nposting rate: {len(posted)}/{len(rows)} = {100.0*len(posted)/len(rows):.0f}%")
    pr = Counter((r["stars"], r["would_post"]) for r in rows)
    print("posting rate by stars:", {s: f"{pr.get((s,'yes'),0)}/{pr.get((s,'yes'),0)+pr.get((s,'no'),0)}" for s in (5,4,3,2,1)})

    # movement vs July month
    up = flat = down = 0
    deltas = []
    for r in rows:
        if r["stars"] is None or r["prior_month_stars"] is None:
            continue
        d = r["stars"] - r["prior_month_stars"]
        deltas.append(d)
        up, flat, down = up + (d > 0), flat + (d == 0), down + (d < 0)
    print(f"\nmovement vs July month: up {up} / flat {flat} / down {down}, mean delta {mean(deltas):+.2f}")

    # per cohort
    print(f"\n{'cohort':<28}{'n':>3}{'July':>6}{'now':>6}{'Δ':>7}{'posted':>8}")
    by = defaultdict(list)
    for r in rows:
        by[r["cohort"]].append(r)
    for c in sorted(by, key=lambda c: -mean([r["stars"] for r in by[c]])):
        rs = by[c]
        jm = mean([r["prior_month_stars"] for r in rs])
        nm = mean([r["stars"] for r in rs])
        p = sum(1 for r in rs if r["would_post"] == "yes")
        print(f"{c:<28}{len(rs):>3}{jm:>6.2f}{nm:>6.2f}{nm-jm:>+7.2f}{p:>8}")

    # coverage bands
    print("\ncoverage vs stars:")
    bands = [("0%", lambda p: p == 0), ("0-10%", lambda p: 0 < p <= 0.10),
             ("10-25%", lambda p: 0.10 < p <= 0.25), ("25-50%", lambda p: 0.25 < p <= 0.50),
             (">50%", lambda p: p > 0.50)]
    for name, f in bands:
        rs = [r for r in rows if r["counterparties_needed"] and f((r["counterparties_installed"] or 0) / r["counterparties_needed"])]
        if rs:
            print(f"  {name:<7} n={len(rs):>3}  mean {mean([r['stars'] for r in rs]):.2f}")
    tot_need = sum(r["counterparties_needed"] or 0 for r in rows)
    tot_inst = sum(r["counterparties_installed"] or 0 for r in rows)
    print(f"  total coverage: {tot_inst}/{tot_need} = {100.0*tot_inst/tot_need:.1f}%")

    # frictions
    fc = Counter()
    for r in rows:
        for code in (r.get("top_frictions") or "").split(";"):
            code = code.strip()
            if code:
                fc[code] += 1
    print("\ntop frictions (personas hit):")
    for code, n in fc.most_common(20):
        print(f"  {code:<18}{n:>4}")

    # locales of posted reviews
    lc = Counter(r["review_locale"] for r in posted)
    print("\nposted review locales:", dict(lc.most_common()))
    ld = Counter(r["review_day"] for r in posted)
    wk1 = sum(v for k, v in ld.items() if k and k <= 7)
    print(f"posted in week 1: {wk1}/{len(posted)}")

    # 0%-coverage law
    zero = [r for r in rows if r["counterparties_needed"] and (r["counterparties_installed"] or 0) == 0]
    nz1 = [r["id"] for r in zero if r["stars"] and r["stars"] > 1]
    print(f"\nzero-coverage personas: {len(zero)}; rating >1★: {len(nz1)}" + (f" -> {nz1[:8]}" if nz1 else ""))

    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
