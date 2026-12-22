#!/usr/bin/env bash
# Plays the farm by machine for many days and gathers what broke. Not part of the gate.
#
#   tools/soak.sh quick [out]          about two minutes: each farmer for 5 days, and 2 days with a guest
#   tools/soak.sh full  [out]          the whole set, about an hour on 4 cores
#   tools/soak.sh late  [out]          three farms played to day 60, then 60 days of what only an old farm has
#   tools/soak.sh mornings [out]       ten seeds, 40 days, the farm closed and opened every morning
#   tools/soak.sh old   [out] <commit>...   saves made by old builds, then played on for 10 days here
#   tools/soak.sh links [out]          a friend over three made-up poor connections, 5 days each (tools/bad_link.py)
#   tools/soak.sh one <name> [out] <words for soak.gd>...    one run, to see a fault again
#
#   GODOT  the Godot executable; without it, `godot` on PATH
#   JOBS   runs side by side (default 3; each takes a core and up to 1 GB)
#
# Every run has a user folder of its own, so no real farm is ever touched. `out` (default: a new
# temporary folder) gets one .json and one .log for each run; tools/soak_report.py sums them up.
# Exit codes: 0 every run finished and found nothing, 1 something was found or a run died, 2 could not start.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." && [ -f project.godot ] || { echo "soak.sh: no project.godot above tools/" >&2; exit 2; }
repo=$PWD
godot=${GODOT:-godot}
"$godot" --headless --version >/dev/null 2>&1 || { echo "soak.sh: no Godot. Set GODOT." >&2; exit 2; }
jobs=${JOBS:-3}
commit=$(git rev-parse HEAD 2>/dev/null || echo unknown)
kind=${1:-quick}
[ $# -gt 0 ] && shift
name=""
if [ "$kind" = one ]; then name=${1:?a name for the run}; shift; fi
out=${1:-}
case "$out" in "" | *=*) out=$(mktemp -d) || exit 2 ;; *) shift ;; esac
mkdir -p "$out" && out=$(cd "$out" && pwd) || exit 2

# play <folder of the game> <script> <name> <words>...
play() {
	local where=$1 script=$2 run=$3 home code
	shift 3
	home=$(mktemp -d) || return 2
	mkdir -p "$home"/{home,data,config,cache}
	(cd "$where" && HOME="$home/home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache" \
		timeout "${LIMIT_S:-3600}" "$godot" --headless --path . --script "res://tools/$script" -- \
		user_root="$home" out="$out" name="$run" commit="$commit" "$@") >"$out/$run.log" 2>&1
	code=$?
	rm -rf "$home"
	# A script that breaks half way still ends with 0, so a run counts only when it says that it got to its end.
	if [ $code -eq 0 ] && ! grep -q '^SOAK DONE\|^SOAK OLD: day\|^SOAK GUEST DONE' "$out/$run.log"; then code=9; fi
	echo "$run: exit $code, $(grep -c '^FAULT' "$out/$run.log") fault(s)"
	[ $code -eq 0 ] || echo "$run" >>"$out/died"
}

# with_guest <name> <words>...
# With link=<weak, bad, ...> the guest joins through tools/bad_link.py, a connection as poor as that.
with_guest() {
	local run=$1 mail link="" guest relay=""
	shift
	mail=$(mktemp -d) || return 2
	for word in "$@"; do case "$word" in link=*) link=${word#link=} ;; esac; done
	if [ -n "$link" ]; then
		python3 tools/bad_link.py --to "$mail/ports" --link "$link" --say "$mail/link" --secs "${LIMIT_S:-3600}" >"$out/$run-link.txt" 2>&1 &
		relay=$!
	fi
	play "$repo" soak.gd "$run-guest" join "mail=$mail" "$@" &
	guest=$!
	play "$repo" soak.gd "$run" host "mail=$mail" "$@"
	wait "$guest"
	[ -z "$relay" ] || { kill "$relay"; wait "$relay"; } 2>/dev/null
	rm -rf "$mail"
}

room() { while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do wait -n; done; }

rm -f "$out/died"
"$godot" --headless --path . --import >"$out/import.log" 2>&1 || { echo "soak.sh: the import failed, see $out/import.log" >&2; exit 2; }
case "$kind" in
	quick)
		for farmer in careful forgetful random; do room; play "$repo" soak.gd "$farmer-1" "farmer=$farmer" seed=1 days=5 & done
		wait
		with_guest coop-1 farmer=careful guest=random seed=1 days=2 ;;
	full)
		for seed in 1 2 3; do for farmer in careful forgetful random; do
			room; play "$repo" soak.gd "$farmer-$seed" "farmer=$farmer" "seed=$seed" days=100 views &
		done; done
		for farmer in careful random; do room; play "$repo" soak.gd "$farmer-open-4" "farmer=$farmer" seed=4 days=100 unlocked odds views & done
		room; play "$repo" soak.gd stickers-1 farmer=careful stickers seed=1 days=100 &
		wait
		with_guest coop-1 farmer=careful guest=careful seed=1 days=20 &
		with_guest coop-2 farmer=careful guest=random seed=2 days=20 &
		wait ;;
	late)
		# Seed 2 lets its calibrations slide until the lab loses its accreditation, seed 3 fills the shelf of farms.
		# The guest joins an old farm too.
		extra=("" "" slide=2 farms)
		for seed in 1 2 3; do
			room
			{
				play "$repo" soak.gd "day60-$seed" farmer=careful "seed=$seed" days=59 "save=$out/day60-$seed.save"
				play "$repo" soak.gd "late-$seed" farmer=careful "seed=$seed" days=60 late views "load=$out/day60-$seed.save" ${extra[$seed]}
			} &
		done
		wait
		room; play "$repo" soak.gd late-forgetful farmer=forgetful seed=1 days=60 late "load=$out/day60-1.save" &
		wait
		with_guest late-coop-1 farmer=careful guest=careful seed=1 days=40 late "load=$out/day60-1.save" &
		with_guest late-coop-2 farmer=careful guest=careful seed=2 days=40 late "load=$out/day60-2.save" &
		wait ;;
	links)
		# One after the other: two games and a relay keep a small computer busy enough to change the times.
		for link in fair weak bad; do with_guest "link-$link" farmer=careful guest=careful seed=1 days=5 rejoin=2 "link=$link"; done ;;
	mornings)
		for seed in 1 2 3 4 5 6 7 8 9 10; do room; play "$repo" soak.gd "mornings-$seed" farmer=careful "seed=$seed" days=40 reopen=1 & done
		wait ;;
	old)
		# Each old build is checked out beside this one, plays ten days its own way and saves.
		for old in "$@"; do
			tree=$(mktemp -d) || { echo "$old" >>"$out/died"; continue; }
			trap 'git worktree remove --force "$tree/game" 2>/dev/null; rm -rf "$tree"' EXIT
			trap 'exit 130' INT TERM
			git worktree add -q --detach "$tree/game" "$old" || { echo "$old" >>"$out/died"; continue; }
			cp tools/soak_old.gd tools/soak_old_play.gd tools/soak_words.gd "$tree/game/tools/"
			(cd "$tree/game" && "$godot" --headless --path . --import) >"$out/import-$old.log" 2>&1
			for start in plain unlocked; do
				[ $start = plain ] && word="" || word=unlocked
				play "$tree/game" soak_old.gd "made-$start-${old:0:8}" days=10 seed=1 "save=$out/$start-${old:0:8}.save" $word
				[ -f "$out/$start-${old:0:8}.save" ] && play "$repo" soak.gd "from-$start-${old:0:8}" farmer=careful seed=1 days=10 "load=$out/$start-${old:0:8}.save"
			done
			git worktree remove --force "$tree/game"
			rm -rf "$tree"
			trap - EXIT INT TERM
		done ;;
	one)
		case " $* " in *" host "*) with_guest "$name" "${@/#host/}" ;; *) play "$repo" soak.gd "$name" "$@" ;; esac ;;
	*) sed -n '2,/^set -u/{/^#/s/^# \{0,1\}//p;}' tools/soak.sh; exit 2 ;;
esac

echo "Runs of $commit are in $out"
python3 tools/soak_report.py "$out" >"$out/report.md" 2>/dev/null && echo "Summed up in $out/report.md"
if [ -f "$out/died" ] || grep -q '^FAULT' "$out"/*.log; then grep -h '^FAULT' "$out"/*.log | cut -c1-240 | sort | uniq -c | sort -rn | head -40; exit 1; fi
echo "Nothing found."
