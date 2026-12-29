#!/bin/bash
# What happens to an online match when the host drops: GODOT=/path/to/godot bash tests/host_drop.sh [scene ...]
#   cable    the host's connection is gone for a while: the match waits, and nobody scores
#   alone    the same, but the host chooses to play on with bots
#   quit     the host ends the game: friends wait behind their button until it is open again
#   gone     the host never comes back: a guest opens the match, and the others and then the old host join it
#   first    the same in the very first round, where all anyone has is the upgrade from the lobby
# "ok" lines say what was checked. Each scene has homes and ports of its own, so they run side by side, about a minute.
cd "$(dirname "$0")/.."
G=${GODOT:-$(command -v godot)}
[ -n "$G" ] || { echo "Set GODOT to a Godot 4.8 program"; exit 2; }
if [ $# != 1 ]; then
	T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
	for s in ${@:-cable alone quit gone first}; do bash "$0" "$s" > "$T/$s" 2>&1; echo $? > "$T/$s.code" & done; wait
	BAD=0
	for s in ${@:-cable alone quit gone first}; do sed "s/^/$s  /" "$T/$s"; [ "$(cat "$T/$s.code")" = 0 ] || BAD=1; done
	exit $BAD
fi
L=${KEEP:+$KEEP/$1}; L=${L:-$(mktemp -d)}; mkdir -p "$L"; declare -A PID; trap 'kill -9 ${PID[@]} 2>/dev/null; [ -n "$KEEP" ] || rm -rf "$L"' EXIT
play() {  # NAME, then what it should do. Everyone has a home of their own.
	HOME=$L/$1 XDG_DATA_HOME=$L/$1 "$G" --headless --path . res://tests/crash.tscn -- --router=none "${@:2}" >> "$L/$1.log" 2>&1 &
	PID[$1]=$!
	disown
}
lines() { wc -l < "$L/$1.log"; }
seen() {  # NAME PATTERN SECONDS [only after this line]
	for _ in $(seq $(($3 * 5))); do tail -n +$((${4:-0} + 1)) "$L/$1.log" | grep -qE "$2" && return 0; sleep 0.2; done
	echo "FAILED  $1 never got to: $2"; tail -n 15 "$L/$1.log"; exit 1
}
ok() { echo "ok      $1"; }
same() { [ "$2" = "$3" ] && ok "$1" || { echo "FAILED  $1"; echo "        $2"; echo "        $3"; exit 1; }; }
# Points, cards and halves of a round, by name, whoever drives and wherever they sit.
score() { grep -E "\] COUNT round $2," "$L/$1.log" | tail -1 | grep -oE '"[^"]*"' | sed -E 's/ \((away|bot)\)//' | sort | tr '\n' ' '; }
port() { grep -oE "PORT [0-9]+" "$L/$1.log" | tail -1 | cut -d' ' -f2; }
finish() { grep -h -A3 "SCRIPT ERROR" "$L"/*.log && exit 1; exit 0; }

CUT=${CUT:-14}
case $1 in
	cable) play host host --cut=3,$CUT;;
	alone) play host host --cut=3,$CUT --play-on;;
	quit) play host host --quit=4;;
	*) play host host;;
esac
seen host "PORT" 20; AT=127.0.0.1:$(port host)
play ann join "$AT" Ann --again; play bob join "$AT" Bob --again
N=4; [ "$1" = first ] && N=1  # the round in which the host goes
seen host "FIGHT round $((N > 1 ? 3 : 1))" 90
case $1 in
cable)
	seen host "CABLE out" 20; seen host "HOLD Lost touch with everyone" 10; FROM=$(lines host)
	seen ann "HOLD Lost touch with Hosty" 12; ok "the host and the guests are told"
	seen host "CABLE in" $((CUT + 10))
	same "nothing happened meanwhile" "" "$(tail -n +$((FROM + 1)) "$L/host.log" | grep -E "COUNT|DRAFT|OVER")"
	seen host "GOES ON" 5; seen ann "GOES ON" 5
	seen host "FIGHT round 4" 60; seen ann "FIGHT round 4" 5; seen bob "FIGHT round 4" 5
	grep "FIGHT round 4" "$L/host.log" | grep -q "(away)" && { echo "FAILED  someone is still away"; exit 1; }
	ok "everyone is in the next round";;
alone)
	seen host "HOLD" 20; seen host "COUNT round 4.*away" 30; ok "bots play on when the host wants that"
	seen host "CABLE in" $((CUT + 10)); FROM=$(lines host)
	seen host "FIGHT round" 60 "$FROM"; seen ann "GOES ON" 10; ok "and friends still get back in";;
quit)
	seen host "TITLE Carry on your match" 60
	for f in ann bob; do seen $f "TITLE .*saved.*Back to Hosty" 10; done; ok "friends read that the match is saved"
	sleep "${GONE:-17}"; seen ann "WAITING" 5; ok "and wait for the host to come back"
	FROM=$(lines host); play host back Hosty
	seen host "COUNT round 4" 40 "$FROM"; seen host "FIGHT round 5" 60 "$FROM"
	same "the same points and cards" "$(score ann 4)" "$(score host 4)"
	seen ann "FIGHT round 5" 5; seen bob "FIGHT round 5" 5; ok "everyone is in the next round";;
gone|first)
	seen ann "FIGHT round $N" 60; kill -9 ${PID[host]}
	seen ann "HOLD.*Host it myself" 40; ok "a guest is offered to host the match"
	WAS=$(score ann $N); kill -9 ${PID[ann]} ${PID[bob]}; FROM=$(lines ann)  # they close their games
	play ann take Ann; seen ann "BUTTON Back to Hosty's game / Host it myself" 10 "$FROM"
	seen ann "PORT" 10; AT=127.0.0.1:$(port ann); play bob join "$AT" Bob
	seen ann "COUNT round $N" 40 "$FROM"
	same "the same points and cards, and a bot has the old host's tank" "$WAS" "$(tail -n +$((FROM + 1)) "$L/ann.log" | grep "COUNT round $N" | grep "Hosty (away)" | head -1 | grep -oE '"[^"]*"' | sed -E 's/ \((away|bot)\)//' | sort | tr '\n' ' ')"
	seen bob "FIGHT round $((N + 1))" 60; ok "it goes on"
	play host join "$AT" Hosty; seen ann "FIGHT.*\"Hosty [0-9]" 40 "$FROM"; ok "the old host can join and has the tank back";;
esac
finish
