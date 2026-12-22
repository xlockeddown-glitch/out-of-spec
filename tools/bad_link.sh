#!/usr/bin/env bash
# Plays a few co-op scenes with two real games over a made-up poor connection. Not part of the gate.
#
#   tools/bad_link.sh <save> <link> <scenes> [out]
#
#   save    a farm to open (a copy; the file is not touched)
#   link    none, fair, weak or bad, see tools/bad_link.py. Made up, not measured on anybody's line.
#   scenes  any of answers,drive,walk,cave,bed,same,twice,gone:9 or cut:4 (seconds without a link, on foot or driving),
#           back:8 or stay:8 (what a gap costs, with and without the way back in), with commas between
#   LINK    more words for tools/bad_link.py, like LINK="--width 32"; back:8 needs "--listen 24711", since the
#           title menu asks at the game's own port
#   WORDS   rtt: says every second how long the link has been quiet and what ENet takes for a trip
#   SEED    of what is lost and how late (default 7)
#   GODOT   the Godot executable; without it, `godot` on PATH
#
# The numbers are for reading. Run one at a time when times matter.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." && [ -f project.godot ] || { echo "bad_link.sh: no project.godot above tools/" >&2; exit 2; }
[ $# -ge 3 ] && [ -f "$1" ] || { sed -n '2,/^set -u/{/^#/s/^# \{0,1\}//p;}' tools/bad_link.sh; exit 2; }
save=$(realpath "$1") link=$2 scenes=$3
out=${4:-$(mktemp -d)}
mkdir -p "$out" && out=$(cd "$out" && pwd) || exit 2
mail=$(mktemp -d) || exit 2
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$mail"' EXIT

# game <name> <words>...
game() {
	local home=$mail/$1 log=$out/$1.log
	shift
	mkdir -p "$home"/{home,data,config,cache}
	HOME="$home/home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
		timeout "${LIMIT_S:-300}" "${GODOT:-godot}" --headless --path . --script res://tools/bad_link_play.gd -- \
		"user_root=$home" "mail=$mail" "$@" >"$log" 2>&1
}

python3 tools/bad_link.py --to "$mail/ports" --link "$link" --seed "${SEED:-7}" ${LINK:-} --say "$mail/link" --secs "${LIMIT_S:-300}" >"$out/link.txt" 2>&1 &
relay=$!
game friend &
friend=$!
game host host "load=$save" "scenes=$scenes" ${WORDS:-}
wait "$friend"
kill "$relay" 2>/dev/null
wait "$relay" 2>/dev/null
grep -h '^PLAY\|^BAD LINK' "$out/host.log" "$out/link.txt"
grep -hA3 'SCRIPT ERROR' "$out"/{host,friend}.log | head -40
grep -q '^BAD LINK DONE' "$out/host.log"
