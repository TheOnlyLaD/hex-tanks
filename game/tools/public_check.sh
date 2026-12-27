#!/bin/bash
# Stops private or working text from reaching this public repository. Looks through every text file in the game.
cd "$(dirname "$0")/.."
if grep -rnIE --exclude-dir=.godot --exclude-dir=build --exclude=public_check.sh \
	"/mnt/|/home/|/root/|Users[/\\\\]|@gmail|cmsg_|chan_|cse_|session_0|DESKTOP-|BEGIN [A-Z ]*PRIVATE|ghp_|sk-ant|\bA's (pick|PC|computer)|\bA (asked|picked|wants|said|chose)\b" .; then
	echo "FAILED  public_check: the text above must not be public"; exit 1
fi
echo "passed  public_check"
