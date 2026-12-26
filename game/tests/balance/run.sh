#!/bin/sh
# run.sh <godot> <output folder> [seconds] [basic] : four rounds jobs side by side, then matches in every mode, then the report.
G=$1; O=$2; S=${3:-100}; B=$4; mkdir -p "$O"
play() { "$G" --headless -s tests/balance/run.gd -- "$1" "$2" "$O/$3.jsonl" "$4" $5 >"$O/$3.log" 2>&1; }
for i in 1 2 3 4; do play rounds "$S" r$i $i $B & done; wait
play matches 60 m1 11 $B & play matches 60 m2 12 2v2 & play matches 60 m3 13 chaos & play matches 60 m4 14 $B & wait
grep -h "ERROR" "$O"/*.log | sort | uniq -c
python3 tests/balance/report.py rounds "$O"/r?.jsonl; echo; python3 tests/balance/report.py matches "$O"/m?.jsonl
