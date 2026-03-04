#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
cd "$ROOT"

echo "== Qarz-Qurs Architecture Audit =="
echo "root: $ROOT"
echo

echo "-- Swift footprint --"
swift_count="$(rg --files -g '*.swift' | wc -l | tr -d ' ')"
swift_total_lines="$(rg --files -g '*.swift' | xargs wc -l | tail -n 1 | awk '{print $1}')"
echo "swift files: $swift_count"
echo "swift lines: $swift_total_lines"
echo

echo "-- Largest Swift files (top 20) --"
rg --files -g '*.swift' | xargs wc -l | sort -nr | head -n 20
echo

echo "-- Oversized files by architecture thresholds --"
echo "views > 500 lines:"
rg --files -g '*.swift' Features \
  | xargs wc -l \
  | awk '$1 > 500 {print}' \
  | sort -nr
echo
echo "viewmodels > 350 lines:"
rg --files -g '*ViewModel.swift' Features \
  | xargs wc -l \
  | awk '$1 > 350 {print}' \
  | sort -nr
echo
echo "models > 300 lines:"
rg --files -g '*.swift' Models \
  | xargs wc -l \
  | awk '$1 > 300 {print}' \
  | sort -nr
echo

echo "-- Repeated private function names (top 40) --"
rg "private func [A-Za-z0-9_]+" -g '*.swift' App Core Models Features \
  | sed -E 's/.*private func ([A-Za-z0-9_]+).*/\1/' \
  | sort | uniq -c | sort -nr | head -n 40
echo

echo "-- Pair/Group chat duplicate private functions --"
comm -12 \
  <(rg "private func [A-Za-z0-9_]+" Features/Pairs/PairChatView.swift | sed -E 's/.*private func ([A-Za-z0-9_]+).*/\1/' | sort -u) \
  <(rg "private func [A-Za-z0-9_]+" Features/Groups/GroupDetailChatView.swift | sed -E 's/.*private func ([A-Za-z0-9_]+).*/\1/' | sort -u)
echo

echo "-- TODO/FIXME/HACK markers --"
rg -n "TODO|FIXME|HACK|XXX" -g '*.swift' App Core Models Features || true
echo

echo "-- Test footprint --"
test_count="$(rg --files -g '*Tests.swift' | wc -l | tr -d ' ')"
test_total_lines="$(rg --files -g '*Tests.swift' | xargs wc -l | tail -n 1 | awk '{print $1}')"
echo "test files: $test_count"
echo "test lines: $test_total_lines"

echo
echo "== End Audit =="
