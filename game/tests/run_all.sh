#!/bin/bash
# Every quick test at once, about a minute: GODOT=/path/to/godot bash tests/run_all.sh
cd "$(dirname "$0")/.."
G=${GODOT:-$(command -v godot)}
[ -n "$G" ] || { echo "Set GODOT to a Godot 4.8 program"; exit 2; }

# A new test gets a line of its own: a name, then what to give to Godot. The longest ones come first, so that no processor waits
# for them at the end.
TESTS="
rivals   -s res://tests/rivals_test.gd
mix      --fixed-fps 60 res://tests/mix_test.tscn
maps     -s res://tests/maps_test.gd -- 12 0/3
maps2    -s res://tests/maps_test.gd -- 12 1/3
maps3    -s res://tests/maps_test.gd -- 12 2/3
clean    --fixed-fps 60 res://tests/clean_test.tscn
soak     -s res://tests/soak_test.gd -- 2 1
soak2    -s res://tests/soak_test.gd -- 2 3
soak3    -s res://tests/soak_test.gd -- 6 1 9999 lobby
sim2     -s res://tests/sim_test.gd -- 5 5
bots     -s res://tests/bots_test.gd
ui       res://ui/tests/ui_test.tscn
custom   -s res://tests/custom_test.gd
sim      -s res://tests/sim_test.gd -- 5 0
pad      res://tests/pad_test.tscn
classes  -s res://tests/class_test.gd
router   -s res://tests/router_test.gd
theme    --fixed-fps 60 res://tests/theme_test.tscn
content  -s res://tests/content_test.gd
team     -s res://tests/team_test.gd
modes    -s res://tests/modes_test.gd
crosshair -s res://tests/crosshair_test.gd
goal     -s res://tests/goal_test.gd
twists   -s res://tests/twists_test.gd
stakes   -s res://tests/stakes_test.gd
finale   -s res://tests/finale_test.gd
party    -s res://tests/party_test.gd
starters -s res://tests/starters_test.gd
lesson   -s res://tests/lesson_test.gd
join     -s res://tests/join_test.gd
nearby   -s res://tests/nearby_test.gd
drop     -s res://tests/drop_test.gd
again    -s res://tests/again_test.gd
looks    -s res://tests/looks_test.gd
weld     -s res://tests/weld_test.gd
bolts    -s res://tests/bolts_test.gd
why      -s res://tests/why_test.gd
knock    -s res://tests/knock_test.gd
goals_seen -s res://tests/goal_show_test.gd
moves    -s res://tests/moves_test.gd
clash    -s res://tests/clash_test.gd
bosses   -s res://tests/boss_looks_test.gd
hunt     -s res://tests/hunt_test.gd
record   -s res://tests/record_test.gd
treasure -s res://tests/treasure_test.gd
quest    -s res://tests/quest_test.gd
gallery  -s res://tests/gallery_test.gd
mice     -s res://tests/mice_test.gd
hints    res://tests/hints_test.tscn
title    --fixed-fps 60 res://tests/title_test.tscn
story    --fixed-fps 60 res://tests/story_test.tscn
alone    --fixed-fps 60 res://tests/alone_test.tscn
walk     --fixed-fps 60 res://tests/pad_walk.tscn -- --router=none 7 500
odd      --fixed-fps 60 res://tests/odd_test.tscn
chat     res://tests/chat_test.tscn
cover1   --fixed-fps 12 res://tests/cover_test.tscn -- cardboard night
cover2   --fixed-fps 12 res://tests/cover_test.tscn -- ink sweet
access   --fixed-fps 60 res://tests/access_test.tscn
audio    res://tests/audio_test.tscn
"

L=$(mktemp -d); trap 'rm -rf "$L"' EXIT
bash tools/public_check.sh || exit 1
timeout 180 "$G" --headless --path . --import > "$L/import" 2>&1
grep -E "SCRIPT ERROR|Parse Error" -A2 "$L/import" && { echo "FAILED  import"; exit 1; }
while read -r NAME ARGS; do
	[ -n "$NAME" ] || continue
	[ "$NAME" = audio ] && wait  # it listens to the clock, so it runs alone
	while [ "$(jobs -rp | wc -l)" -ge $((2 * $(nproc))) ]; do wait -n; done
	mkdir "$L/home-$NAME"  # settings of its own: not yours, nor those another test is just saving
	{ HOME=$L/home-$NAME XDG_DATA_HOME=$L/home-$NAME timeout 600 "$G" --headless --path . $ARGS > "$L/$NAME" 2>&1 < /dev/null; echo $? > "$L/$NAME.code"; } &
done <<< "$TESTS"
wait
BAD=0
while read -r NAME ARGS; do
	[ -n "$NAME" ] || continue
	if [ "$(cat "$L/$NAME.code")" = 0 ] && ! grep -q "SCRIPT ERROR" "$L/$NAME"; then
		echo "passed  $NAME"
	else
		BAD=1; echo "FAILED  $NAME$([ "$(cat "$L/$NAME.code")" = 124 ] && echo ", stopped after 10 minutes")"; grep -iE "SCRIPT ERROR|WRONG|FAIL|problem" -A2 "$L/$NAME" | head -12
	fi
done <<< "$TESTS"
exit $BAD
