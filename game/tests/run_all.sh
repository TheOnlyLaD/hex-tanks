#!/bin/bash
# Every quick test at once, about a minute: GODOT=/path/to/godot bash tests/run_all.sh
cd "$(dirname "$0")/.."
G=${GODOT:-$(command -v godot)}
[ -n "$G" ] || { echo "Set GODOT to a Godot 4.8 program"; exit 2; }
L=$(mktemp -d); trap 'rm -rf "$L"' EXIT
bash tools/public_check.sh || exit 1
timeout 180 "$G" --headless --path . --import > "$L/import" 2>&1
grep -E "SCRIPT ERROR|Parse Error" -A2 "$L/import" && { echo "FAILED  import"; exit 1; }
one() { timeout 200 "$G" --headless --path . "${@:2}" > "$L/$1" 2>&1; echo $? > "$L/$1.code"; }
for t in sim content modes lesson drop maps again bots; do one $t -s res://tests/${t}_test.gd & done
one soak -s res://tests/soak_test.gd -- 4 &
one ui res://ui/tests/ui_test.tscn &
one title --fixed-fps 60 res://tests/title_test.tscn &
HOME=$L XDG_DATA_HOME=$L one pad res://tests/pad_test.tscn &  # its own settings, not yours
wait
BAD=0
for t in sim content modes lesson drop maps again bots soak ui title pad; do
	if [ "$(cat "$L/$t.code")" = 0 ] && ! grep -q "SCRIPT ERROR" "$L/$t"; then
		echo "passed  $t"
	else
		BAD=1; echo "FAILED  $t"; grep -iE "SCRIPT ERROR|WRONG|FAIL|problem" -A2 "$L/$t" | head -12
	fi
done
exit $BAD
