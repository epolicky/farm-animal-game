#!/bin/sh
# Runs the eleven independent test parts at the same time. Usage: tests/run.sh <godot console exe>
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
for p in core range breed night input land raid oldsave social poultry goats; do
	timeout 120 "$1" --headless --fixed-fps 30 --path . -- --test $p > "$out/$p.log" 2>&1 &
done
wait
for p in core range breed night input land raid oldsave social poultry goats; do echo "== $p"; grep -E "PASS|FAIL|ERROR|RESULT|at:" "$out/$p.log"; done
