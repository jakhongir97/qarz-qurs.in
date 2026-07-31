#!/usr/bin/env python3
"""Aggregate the 222-persona cohort TSVs into exact week/month statistics.

Every number in the report comes from here, not from a model's arithmetic.
Run:  python3 aggregate.py [cohorts_dir]
"""
import csv
import glob
import os
import statistics
import sys
from collections import Counter, defaultdict

HEADER = [
    "id", "name", "age", "gender", "region", "occupation", "income_uzs_month",
    "device", "ios", "carrier", "language", "scenario", "counterparties_installed",
    "counterparties_needed", "myid_status", "first_value_day", "week_stars",
    "month_stars", "churn_day", "recommend", "top_frictions", "week_comment_en",
    "month_comment_en",
]

INT_FIELDS = ["age", "first_value_day", "week_stars", "month_stars", "churn_day"]


def load(cohorts_dir):
    rows, problems = [], []
    for path in sorted(glob.glob(os.path.join(cohorts_dir, "*.tsv"))):
        cohort = os.path.basename(path)[:-4]
        with open(path, newline="", encoding="utf-8") as fh:
            lines = [ln for ln in fh.read().splitlines() if ln.strip()]
        if not lines:
            problems.append(f"{cohort}: empty file")
            continue
        head = lines[0].split("\t")
        if head != HEADER:
            missing = set(HEADER) - set(head)
            extra = set(head) - set(HEADER)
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
            for f in ("week_stars", "month_stars"):
                if r[f] is not None and not 1 <= r[f] <= 5:
                    problems.append(f"{cohort} line {i} ({r.get('id')}): {f}={r[f]} out of range")
            rows.append(r)
    return rows, problems


def dist(rows, field):
    c = Counter(r[field] for r in rows if r.get(field))
    return {s: c.get(s, 0) for s in (5, 4, 3, 2, 1)}


def mean(rows, field):
    vals = [r[field] for r in rows if r.get(field) is not None]
    return statistics.mean(vals) if vals else 0.0


def median(rows, field):
    vals = [r[field] for r in rows if r.get(field) is not None]
    return statistics.median(vals) if vals else 0.0


def pct(n, d):
    return f"{100.0 * n / d:.0f}%" if d else "n/a"


def bar(dist_map, total):
    out = []
    for s in (5, 4, 3, 2, 1):
        n = dist_map[s]
        out.append(f"  {s}* {'#' * round(40 * n / total) if total else '':<40} {n:>3}  {pct(n, total)}")
    return "\n".join(out)


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "cohorts")
    rows, problems = load(d)
    n = len(rows)
    print(f"PERSONAS PARSED: {n}")
    if problems:
        print(f"\nDATA PROBLEMS ({len(problems)}):")
        for p in problems[:60]:
            print("  ! " + p)
    if not n:
        return 1

    wd, md = dist(rows, "week_stars"), dist(rows, "month_stars")
    print(f"\n=== WEEK (day 7) ===  mean {mean(rows,'week_stars'):.2f}  median {median(rows,'week_stars'):.1f}")
    print(bar(wd, n))
    print(f"\n=== MONTH (day 30) ===  mean {mean(rows,'month_stars'):.2f}  median {median(rows,'month_stars'):.1f}")
    print(bar(md, n))

    delta = [r["month_stars"] - r["week_stars"] for r in rows
             if r.get("month_stars") is not None and r.get("week_stars") is not None]
    print(f"\nWeek->month movement: up {sum(1 for x in delta if x > 0)}, "
          f"flat {sum(1 for x in delta if x == 0)}, down {sum(1 for x in delta if x < 0)}, "
          f"mean delta {statistics.mean(delta):+.2f}" if delta else "")

    print("\n=== BY COHORT ===")
    print(f"{'cohort':<24}{'n':>4}{'week':>7}{'month':>7}{'churn':>7}{'firstval':>9}{'rec=yes':>9}")
    by = defaultdict(list)
    for r in rows:
        by[r["cohort"]].append(r)
    for k in sorted(by):
        g = by[k]
        ch = sum(1 for r in g if r.get("churn_day"))
        fv = sum(1 for r in g if r.get("first_value_day"))
        rec = sum(1 for r in g if r.get("recommend", "").lower() == "yes")
        print(f"{k:<24}{len(g):>4}{mean(g,'week_stars'):>7.2f}{mean(g,'month_stars'):>7.2f}"
              f"{ch:>7}{fv:>9}{rec:>9}")

    print("\n=== FUNNEL ===")
    fv = sum(1 for r in rows if r.get("first_value_day"))
    print(f"Reached first value at all:      {fv}/{n}  {pct(fv,n)}")
    fv7 = sum(1 for r in rows if r.get("first_value_day") and r["first_value_day"] <= 7)
    print(f"  ...by day 7:                   {fv7}/{n}  {pct(fv7,n)}")
    ch = sum(1 for r in rows if r.get("churn_day"))
    print(f"Churned before day 30:           {ch}/{n}  {pct(ch,n)}")
    ch7 = sum(1 for r in rows if r.get("churn_day") and r["churn_day"] <= 7)
    print(f"  ...within the first week:      {ch7}/{n}  {pct(ch7,n)}")

    print("\nRecommend:")
    for k, v in Counter(r.get("recommend", "?").lower() for r in rows).most_common():
        print(f"  {k:<8}{v:>4}  {pct(v,n)}")
    print("\nMyID:")
    for k, v in Counter(r.get("myid_status", "?").lower() for r in rows).most_common():
        print(f"  {k:<14}{v:>4}  {pct(v,n)}")
    print("\nLanguage:")
    for k, v in Counter(r.get("language", "?") for r in rows).most_common():
        print(f"  {k:<10}{v:>4}  {pct(v,n)}")

    inst = sum(int(r["counterparties_installed"]) for r in rows
               if str(r.get("counterparties_installed", "")).isdigit())
    need = sum(int(r["counterparties_needed"]) for r in rows
               if str(r.get("counterparties_needed", "")).isdigit())
    print(f"\nCounterparty coverage: {inst}/{need} needed counterparties were reachable in-app  {pct(inst,need)}")

    print("\n=== TOP FRICTIONS (personas hit) ===")
    fc = Counter()
    for r in rows:
        for f in str(r.get("top_frictions", "")).split(";"):
            f = f.strip()
            if f:
                fc[f] += 1
    for k, v in fc.most_common(30):
        print(f"  {k:<14}{v:>4}  {pct(v,n)}")

    print("\n=== LOWEST-RATED PERSONAS (month) ===")
    for r in sorted(rows, key=lambda r: (r.get("month_stars") or 9))[:12]:
        print(f"  {r['month_stars']}* {r['name']} ({r['region']}, {r['occupation']}): {r['month_comment_en'][:110]}")
    print("\n=== HIGHEST-RATED PERSONAS (month) ===")
    for r in sorted(rows, key=lambda r: -(r.get("month_stars") or 0))[:12]:
        print(f"  {r['month_stars']}* {r['name']} ({r['region']}, {r['occupation']}): {r['month_comment_en'][:110]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
