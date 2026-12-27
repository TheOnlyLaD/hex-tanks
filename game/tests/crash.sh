#!/bin/bash
# An online match in which a guest and then the host crash and come back, about a minute: GODOT=/path/to/godot bash tests/crash.sh
# "ok" means that the scores and cards were the same before and after.
cd "$(dirname "$0")/.."
G=${GODOT:-$(command -v godot)}
L=$(mktemp -d); trap 'kill -9 ${PID[@]} 2>/dev/null; rm -rf "$L"' EXIT
AT=${AT:-127.0.0.1:24642}   # where the guests knock: put a bad connection in between if you like, or say "code"
SIGNAL=${SIGNAL:-ws://127.0.0.1:1/x}   # the matchmaking server, needed for AT=code
play() {  # NAME, then what it should do. Everyone has a home of their own.
	HOME=$L/$1 XDG_DATA_HOME=$L/$1 "$G" --headless --path . res://tests/crash.tscn -- --signal=$SIGNAL "${@:2}" >> "$L/$1.log" 2>&1 &
	PID[$1]=$!
	disown
}
declare -A PID
until_seen() {  # NAME PATTERN SECONDS, looks only at lines after the last mark
	for _ in $(seq $(($3 * 5))); do tail -n +$((${FROM:-0} + 1)) "$L/$1.log" | grep -qE "$2" && return 0; sleep 0.2; done
	echo "FAILED  $1 never got to: $2"; tail -n 12 "$L/$1.log"; exit 1
}
score() { grep -E "round $2," "$L/$1.log" | grep -E "COUNT" | tail -1 | sed 's/.*first to/first to/; s/ (away)//g; s/ (bot)//g'; }
play host host; until_seen host "CODE" 20
[ "$AT" = code ] && AT=$(grep -oE "CODE [a-z]+" "$L/host.log" | cut -d" " -f2)
play ann join "$AT" Ann; play bob join "$AT" Bob
until_seen host "FIGHT round 3" 90

echo "Ann crashes"; kill -9 ${PID[ann]}
until_seen host "Ann \(away\)" 8
FROM=$(wc -l < "$L/ann.log"); play ann back Ann
until_seen ann "BUTTON Back to Hosty's game" 10
until_seen ann "round" 20; FROM=0
grep -q "SCRIPT ERROR" "$L"/*.log && { grep -h -A3 "SCRIPT ERROR" "$L"/*.log; exit 1; }
tail -1 "$L/host.log"
N=$(grep -oE "COUNT round [0-9]+" "$L/host.log" | tail -1 | grep -oE "[0-9]+$"); until_seen host "FIGHT round $((N + 1))," 60
tail -1 "$L/host.log" | grep -q "Ann (" && { echo "FAILED  a bot still drives for Ann"; exit 1; }
echo "ok      Ann is back"

echo "The host crashes"; kill -9 ${PID[host]}; WAS=$(tail -1 "$L/host.log"); sleep ${GONE:-8}
N=$(grep -oE "(COUNT|DRAFT) round [0-9]+" "$L/host.log" | tail -1 | grep -oE "[0-9]+$"); BEFORE=$(score host $N)
FROM=$(wc -l < "$L/host.log"); play host back Hosty
until_seen host "BUTTON Carry on your match" 10
until_seen host "LOBBY round 0, .*(Ann|Bob) [0-9].*(Ann|Bob) [0-9]" 40
until_seen host "COUNT round $N," 40
AFTER=$(score host $N)
echo "before: $BEFORE"; echo "after:  $AFTER"
[ "$BEFORE" = "$AFTER" ] && echo "ok      the match goes on in round $N" || { echo "FAILED  not the same match"; BAD=1; }
until_seen host "FIGHT round $((N + 1))," 60; FROM=0
for f in ann bob; do until_seen $f "FIGHT round $((N + 1))," 5; done
echo "ok      everyone is in the next round"
grep -hE -A3 "SCRIPT ERROR|FAILED|LOST" "$L"/*.log && BAD=1
exit ${BAD:-0}
