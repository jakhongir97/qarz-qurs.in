#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
cd "$ROOT"

echo "== WePay Architecture Audit =="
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

echo "-- Repeated private function names (top 40) --"
rg "private func [A-Za-z0-9_]+" -g '*.swift' App Core Models Features \
  | sed -E 's/.*private func ([A-Za-z0-9_]+).*/\1/' \
  | sort | uniq -c | sort -nr | head -n 40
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
