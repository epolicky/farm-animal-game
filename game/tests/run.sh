#!/bin/sh
# Runs the twelve independent test parts at the same time. Usage: tests/run.sh <godot console exe>
# Exits 1 if any part fails, crashes or times out.
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
for p in core range breed night input land raid oldsave social rooster poultry goats; do
	timeout 120 "$1" --headless --fixed-fps 30 --path . -- --test $p > "$out/$p.log" 2>&1 &
done
wait
status=0
for p in core range breed night input land raid oldsave social rooster poultry goats; do
	echo "== $p"
	grep -E "PASS|FAIL|ERROR|RESULT|at:" "$out/$p.log"
	if ! grep -q "RESULT 0 failures" "$out/$p.log"; then
		echo "!! $p did not pass"
		status=1
	fi
done
exit $status
