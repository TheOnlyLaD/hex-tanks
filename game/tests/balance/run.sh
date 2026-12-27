#!/bin/sh
# run.sh <godot> <output folder> [seconds] : four rounds jobs side by side, two with Hard bots and two with Normal ones, then matches in every mode, then the report.
G=$1; O=$2; S=${3:-300}; mkdir -p "$O"
play() { BOTS=$1 "$G" --headless -s tests/balance/run.gd -- "$2" "$3" "$O/$4.jsonl" "$5" $6 >"$O/$4.log" 2>&1; }
play hard rounds "$S" hard1 1 & play hard rounds "$S" hard2 2 & play normal rounds "$S" normal1 3 & play normal rounds "$S" normal2 4 & wait
play normal matches 90 m1 11 & play normal matches 90 m2 12 2v2 & play normal matches 90 m3 13 chaos & play normal matches 90 m4 14 boss & wait
grep -h "ERROR" "$O"/*.log | sort | uniq -c
python3 tests/balance/report.py rounds "$O"/hard?.jsonl "$O"/normal?.jsonl; echo
python3 tests/balance/report.py compare "hard=$O/hard?.jsonl" "normal=$O/normal?.jsonl"; echo
python3 tests/balance/report.py matches "$O"/m?.jsonl
