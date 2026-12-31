#!/usr/bin/env bash
# Quick check before a slice joins a batch. No tests. For the full gate use tools/gate.sh.
# Set GODOT to the executable (the _console.exe build on Windows), or put godot on PATH.
set -u
STEP_LIMIT_S=600
failed=0

stop() { echo "prejoin.sh: $1" >&2; echo "PREJOIN FAILED"; exit 2; }

cd "$(dirname "${BASH_SOURCE[0]}")/.." && [ -f project.godot ] || stop "no project.godot above tools/"
case "$(uname -s)" in
	Linux) windows=0 ;;
	MINGW* | MSYS* | CYGWIN*) windows=1 ;;
	*) stop "only Linux and Git Bash on Windows are supported" ;;
esac
timeout --version >/dev/null 2>&1 || stop "the timeout command from GNU coreutils was not found"

# Keep logs outside the checkout even if TMPDIR points into it.
tmp=$(cd "${TMPDIR:-/tmp}" && pwd -P) || stop "could not find the temporary folder"
case "$tmp/" in "$(pwd -P)/"*) tmp=/tmp ;; esac
run=$(mktemp -d "$tmp/oos-prejoin-XXXXXX") || stop "could not make a folder for the logs"

# As in gate.sh, signal only jobs of this shell that are still running.
clean_up() {
	trap - EXIT INT TERM
	local left
	left=$(jobs -rp)
	[ -z "$left" ] || kill $left 2>/dev/null
	wait
	rm -rf "${run:?}/user"
}
trap clean_up EXIT
trap 'echo "PREJOIN FAILED"; exit 130' INT TERM

echo "Not the full gate. No tests run."
echo "logs in $run"
head=$(git rev-parse HEAD) || head=unknown
if ! changes=$(git status --porcelain --untracked-files=all) || [ "$head" = unknown ]; then
	tree="tree state unknown"
	failed=1
elif [ -n "$changes" ]; then
	tree="uncommitted changes"
else
	tree="tree clean"
fi
echo "commit $head, $tree"

# Run in a background job so the interrupt trap can stop timeout and its child.
run_import() {
	local godot=${GODOT:-godot} wanted version data
	data="$run/user/import"
	mkdir -p "$data" || return 1
	if [ $windows = 1 ]; then
		data=$(cygpath -m "$data") || return 1
		export APPDATA=$data LOCALAPPDATA=$data
	fi
	export XDG_DATA_HOME=$data XDG_CONFIG_HOME=$data XDG_CACHE_HOME=$data

	wanted=$(sed -n 's|^config/features=PackedStringArray("\([0-9.]*\)".*|\1|p' project.godot)
	version=$(timeout "$STEP_LIMIT_S" "$godot" --headless --version 2>/dev/null | tr -d '\r' | tail -n 1)
	case "$version" in
		"$wanted".*) ;;
		"") echo "ERROR: Set GODOT to Godot $wanted (the _console.exe build on Windows)."; return 1 ;;
		*) echo "ERROR: This project needs Godot $wanted, found $version."; return 1 ;;
	esac
	exec timeout "$STEP_LIMIT_S" "$godot" --headless --path . --editor --import
}

line() { printf '%-18s %-7s %3d s %s\n' "$1" "$2" "$((SECONDS - start))" "${3:-}"; }

failure() {
	failed=1
	line "$1" FAILED "exit $2, see $3.log"
	grep -E "$4" "$run/$3.log" | tr -d '\r' | cut -c1-300 | head -n 8 | sed 's/^/    /'
}

start=$SECONDS
run_import >"$run/import.log" 2>&1 </dev/null &
wait "$!"
code=$?
if ! ls -d "$run"/user/import/[Gg]odot/app_userdata >/dev/null 2>&1; then
	echo "ERROR: Could not verify Godot used its private folder." >>"$run/import.log"
fi
if [ $code -ne 0 ] || grep -qE 'ERROR|WARNING' "$run/import.log"; then
	failure import "$code" import 'ERROR|WARNING'
else
	line import ok
fi

export PYTHONUTF8=1
python=""
for name in python3 python; do
	# Windows can have a python3 that only opens the Store.
	if "$name" -c 'import sys; sys.exit(sys.version_info < (3, 9))' >/dev/null 2>&1; then python=$name; break; fi
done

check() {
	local log="$run/$2.log" code
	start=$SECONDS
	if [ -n "$python" ]; then
		timeout "$STEP_LIMIT_S" "$python" "tools/check_$3.py" >"$log" 2>&1 </dev/null &
		wait "$!"
		code=$?
	else
		echo "Python 3.9 or later not found" >"$log"
		code=1
	fi
	if [ $code -eq 0 ] && grep -qF ' 0 problem(s)' "$log"; then
		line "$1" ok
	else
		failure "$1" "$code" "$2" .
	fi
}

check "SP 811" sp811 sp811
check "copy and UI" copy copy_and_ui
check "design principles" principles principles_pin

# The import can write files that should have been committed.
if ! after=$(git status --porcelain --untracked-files=all) || [ "$after" != "${changes:-}" ] || [ "$(git rev-parse HEAD)" != "$head" ]; then
	echo "The checkout changed during the run. Look at it, commit what belongs and run this again:"
	printf '%s\n' "$after" | head -n 8 | sed 's/^/    /'
	failed=1
fi

[ -z "${changes:-}" ] || echo "Note: there were uncommitted changes, so this result is not for the commit alone."
echo "total $SECONDS s"
if [ $failed -ne 0 ]; then echo "PREJOIN FAILED"; exit 1; fi
echo "PREJOIN OK"
