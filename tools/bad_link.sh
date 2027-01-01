#!/usr/bin/env bash
# Plays a few co-op scenes with two real games over a made-up poor connection. Not part of the gate.
#
#   tools/bad_link.sh <save> <link> <scenes> [out]
#
#   save    a farm to open (a copy; the file is not touched), or "far" for a made-up farm that is far along
#   link    none, fair, weak or bad, see tools/bad_link.py. Made up, not measured on anybody's line.
#   scenes  any of answers,drive,walk,cave,bed,same,twice,gone:9 or cut:4 (seconds without a link, on foot or driving),
#           back:8 or stay:8 (what a gap costs, with and without the way back in), with commas between
#   LINK    more words for tools/bad_link.py, like LINK="--width 32"; back:8 needs "--listen 24711", since the
#           title menu asks at the game's own port
#   WORDS   rtt: says every second how long the link has been quiet and what ENet takes for a trip
#   WITH    another file with scenes: WITH=places takes them from tools/bad_link_places.gd
#   SEED    of what is lost and how late (default 7)
#   GODOT   the Godot executable; without it, `godot` on PATH. On Windows the console one, in Git Bash.
#   LIMIT_S seconds after which both games stop by themselves (default 300)
#
# The numbers are for reading. Run one at a time when times matter.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." && [ -f project.godot ] || { echo "bad_link.sh: no project.godot above tools/" >&2; exit 2; }
[ $# -ge 3 ] && { [ -f "$1" ] || [ "$1" = far ]; } || { sed -n '2,/^set -u/{/^#/s/^# \{0,1\}//p;}' tools/bad_link.sh; exit 2; }
save=$1 link=$2 scenes=$3
[ "$save" = far ] || save=$(realpath "$save")
out=${4:-$(mktemp -d)}
mkdir -p "$out" && out=$(cd "$out" && pwd) || exit 2
mail=$(mktemp -d) || exit 2
python=python3
if command -v cygpath >/dev/null; then  # Git Bash on Windows: Godot and Python want C:/ paths there
	mail=$(cygpath -m "$mail") save=$([ "$save" = far ] && echo far || cygpath -m "$save")
	python=python
fi
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$mail"' EXIT

# game <name> <words>...
game() {
	local home=$mail/$1 log=$out/$1.log
	shift
	mkdir -p "$home"/{home,data,config,cache}
	# APPDATA is where Windows keeps the real saves. tools/bad_link_play.gd checks where it ended up.
	APPDATA="$home/data" LOCALAPPDATA="$home/cache" HOME="$home/home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
		timeout "$((${LIMIT_S:-300} + 30))" "${GODOT:-godot}" --headless --path . --script res://tools/bad_link_play.gd -- \
		"user_root=$home" "mail=$mail" "limit=${LIMIT_S:-300}" "with=${WITH:-}" "$@" >"$log" 2>&1
}

if [ "$save" = far ]; then
	save=$mail/far.save
	game maker "make=$save"
	[ -f "$save" ] || { grep -hA3 '^BAD LINK\|^PLAY\|ERROR' "$out/maker.log" | head -40; exit 1; }
fi
"$python" tools/bad_link.py --to "$mail/ports" --link "$link" --seed "${SEED:-7}" ${LINK:-} --say "$mail/link" --secs "${LIMIT_S:-300}" >"$out/link.txt" 2>&1 &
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
