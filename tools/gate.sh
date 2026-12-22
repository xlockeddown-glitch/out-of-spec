#!/usr/bin/env bash
# The full test gate, for Linux and Git Bash on Windows. Run it from anywhere:
#
#   tools/gate.sh [--jobs=<n>] [--only=<pattern>] [--wait | --no-wait]
#
# Steps: import, all tests and a boot check in both looks, and the SP 811 check. The screen
# gets one line per step plus the names of failing tests; everything else goes to log files.
#
#   GODOT            the Godot executable; without it, `godot` on PATH. On Windows, use the
#                    _console.exe build, so that each run waits and returns its exit code.
#   --jobs=<n>       test processes side by side (default: the CPU count, at most 4). Each
#                    needs up to a few GB of memory, so give a small PC fewer.
#   --only=<pattern> run only some test files, as in run_tests.gd. NOT a full gate.
#   --wait           before each test process starts, wait until at least 4 GB of memory is
#                    free and fewer than two other test runs are going, and start the test
#                    processes 6 s apart. Prints "waiting for memory". On by default in Git
#                    Bash on Windows, where one PC often does other work; off on Linux.
#   --no-wait        turn that off, for a PC that is yours alone.
#
# The last lines repeat the full commit and say "tree clean" or "N changed files". Changed
# tracked files, or new .gd/.tscn/.tres/.json/.gdshader files, are checked at the start and
# at the end; other new files are counted and listed but do not block.
#
# Exit codes (the last line says which):
#   0  GATE GREEN: a full gate, all passed, on a clean tree
#   1  GATE RED: something failed
#   2  the gate could not start (no Godot, wrong version, no Python, waited too long)
#   3  GATE INCOMPLETE: a test run stopped before its "Tests:" line, or not every file ran
#   4  SUBSET PASSED: --only was used, so this is NOT a full gate, even though nothing failed
#   5  GATE PASSED ON A CHANGED TREE: nothing failed, but the tree was not the commit shown
#      (an exit 1 or 3 on a changed tree keeps 1 or 3, and also prints the changes)
set -u

TEST_LIMIT_S=3600   # for one test process; the runner has its own, shorter watchdog
STEP_LIMIT_S=600    # for the import and for each boot
MIN_FREE_KB=4194304 # --wait: memory that must be free before a test process starts (4 GB)
MAX_OTHER_RUNS=1    # --wait: other test runs allowed to be going (fewer than two)
SPACING_S=6         # --wait: seconds between the starts of test processes
WAIT_LIMIT_S=7200   # --wait: give up after this long for one process
MAX_NAMES=40        # failing tests listed on screen

stop() { echo "gate.sh: $1" >&2; exit 2; }

# ---- options ---------------------------------------------------------------------------

only=""
jobs=""
case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) wait_for_memory=1 ;; *) wait_for_memory=0 ;; esac
for arg in "$@"; do
	case "$arg" in
		--only=?*) only="${only:+$only,}${arg#--only=}" ;;
		--jobs=*) jobs=${arg#--jobs=} ;;
		--wait) wait_for_memory=1 ;;
		--no-wait) wait_for_memory=0 ;;
		-h | --help) sed -n '2,/^set -u/{/^#/s/^# \{0,1\}//p;}' "$0"; exit 0 ;;
		*) stop "unknown or empty option '$arg'. Usage: tools/gate.sh [--jobs=<n>] [--only=<pattern>] [--wait | --no-wait]" ;;
	esac
done
if [ -z "$jobs" ]; then
	jobs=$(nproc 2>/dev/null) || jobs=1
	[ "$jobs" -le 4 ] || jobs=4
fi
case "$jobs" in *[!0-9]* | "" | 0*) stop "--jobs needs a whole number from 1, got '$jobs'" ;; esac

cd "$(dirname "${BASH_SOURCE[0]}")/.." && [ -f project.godot ] || stop "no project.godot above tools/"

# ---- tools -----------------------------------------------------------------------------

case "$(uname -s)" in
	Linux) windows=0 ;;
	MINGW* | MSYS* | CYGWIN*) windows=1 ;;
	# Godot on macOS ignores the variables below, so a run would use the player's own folder.
	*) stop "only Linux and Git Bash on Windows are supported, not $(uname -s)" ;;
esac

godot=${GODOT:-godot}
wanted=$(sed -n 's/^config\/features=PackedStringArray("\([0-9.]*\)".*/\1/p' project.godot)
version=$("$godot" --headless --version 2>/dev/null </dev/null | tr -d '\r' | tail -n 1)
if [ -z "$version" ]; then
	if [ -n "${GODOT:-}" ]; then
		stop "GODOT is set to '$GODOT', but that does not run as Godot. Point it at the Godot $wanted executable (on Windows, the _console.exe one)."
	fi
	stop "Godot not found. Set GODOT to the Godot $wanted executable (on Windows, the _console.exe one), or put it on PATH as godot."
fi
case "$version" in
	"$wanted".*) ;;
	*) stop "this project needs Godot $wanted, but '$godot' is $version" ;;
esac

python=""
for name in python3 python; do
	# Windows can have a python3 that only opens the Store, so try it out.
	if "$name" -c 'import sys; sys.exit(sys.version_info < (3, 9))' >/dev/null 2>&1; then python=$name; break; fi
done
[ -n "$python" ] || stop "Python 3.9 or later not found; tools/check_sp811.py needs it"

# ---- running Godot ---------------------------------------------------------------------

# Windows has a timeout.exe of its own that does something else.
timeout --version >/dev/null 2>&1 || stop "the timeout command from GNU coreutils was not found"

run=$(mktemp -d "${TMPDIR:-/tmp}/oos-gate-XXXXXX") && [ -d "$run" ] || stop "could not make a folder for the logs"

native() { if [ $windows = 1 ]; then cygpath -m "$1"; else echo "$1"; fi; }

# run_godot <name> <seconds> <argument>...: Godot with a new, empty user:// folder of its own,
# so it never reads or writes a player's farm. Its console goes to <name>.log.
run_godot() {
	local name=$1 limit=$2 data
	shift 2
	mkdir -p "$run/user/$name"
	data=$(native "$run/user/$name")
	export XDG_DATA_HOME=$data XDG_CONFIG_HOME=$data XDG_CACHE_HOME=$data
	if [ $windows = 1 ]; then export APPDATA=$data LOCALAPPDATA=$data; fi
	exec timeout "$limit" "$godot" --headless --path . "$@" >"$run/$name.log" 2>&1 </dev/null
}

# Only jobs of this script that are still running are killed: a process id of a part that
# ended long ago may belong to someone else's program by now.
clean_up() {
	trap - EXIT INT TERM
	local left
	left=$(jobs -rp)
	[ -z "$left" ] || kill $left 2>/dev/null
	wait
	rm -rf "${run:?}/user"
}
trap clean_up EXIT
trap 'echo "GATE STOPPED"; exit 130' INT TERM

failed=0
incomplete=0

# line <step> <ok|FAILED|INCOMPLETE> <detail>
line() { printf '%-15s %-10s %s\n' "$1" "$2" "$3"; }

declare -A pid_of
running() { jobs -rp | wc -l | tr -d ' '; }

# memory_state: "<free kB> <test runs going>" from Windows, or nothing if it cannot be read.
# The Windows console build of Godot starts a second Godot process, so a run counts once, by its parent.
memory_state() {
	powershell.exe -NoProfile -NonInteractive -Command '$m = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory; $p = @(Get-CimInstance Win32_Process | Where-Object { $_.Name -like "Godot*" -and $_.CommandLine -like "*run_tests.gd*" }); $ids = @($p | ForEach-Object { $_.ProcessId }); $n = @($p | Where-Object { $ids -notcontains $_.ParentProcessId }).Count; Write-Output ($m.ToString() + " " + $n)' \
		2>/dev/null </dev/null | tr -d '\r' | tail -n 1
}
tests_started=0
told_blind=0
# throttle: with --wait, until memory and other test runs allow one more test process.
throttle() {
	[ $wait_for_memory = 1 ] || return 0
	local waited=0 state free others mine told=0
	while :; do
		state=$(memory_state)
		read -r free others <<<"$state"
		case "$free$others" in
			"" | *[!0-9]*)
				if [ $told_blind = 0 ]; then
					echo "waiting for memory: cannot read free memory or other test runs here, so not waiting (--no-wait hides this)"
					told_blind=1
				fi
				break ;;
		esac
		mine=$(running)
		others=$((others - mine))
		[ $others -ge 0 ] || others=0
		if [ "$free" -ge $MIN_FREE_KB ] && [ "$others" -le $MAX_OTHER_RUNS ]; then break; fi
		if [ $waited -ge $WAIT_LIMIT_S ]; then
			stop "gave up after $WAIT_LIMIT_S s waiting for memory ($((free / 1024)) MB free, $others other test runs). Use --no-wait to start anyway."
		fi
		if [ $told = 0 ] || [ $((waited % 60)) -eq 0 ]; then
			echo "waiting for memory: $((free / 1024)) MB free (need $((MIN_FREE_KB / 1024))), $others other test run(s) going (at most $MAX_OTHER_RUNS)"
			told=1
		fi
		sleep 5
		waited=$((waited + 5))
	done
	[ $tests_started = 0 ] || sleep $SPACING_S
	tests_started=1
}

# start <name> <seconds> <argument>...: run_godot in the background, once a job is free.
start() {
	while [ "$(running)" -ge "$jobs" ]; do sleep 0.5; done
	case "$1" in tests-*) throttle ;; esac
	run_godot "$@" &
	pid_of[$1]=$!
}

# start_tests <name> <look> [<--only=...>]: one test process. Godot also writes its own log,
# <name>.own.log. Results are read from that one: test_runner_exit_code.gd starts more test
# runners, and on Linux their FAIL and "Tests:" lines land in this process's console too.
start_tests() {
	local name=$1 look=$2
	shift 2
	start "$name" "$TEST_LIMIT_S" --log-file "$(native "$run/$name.own.log")" \
		--script res://tests/run_tests.gd -- "$@" "cute_look=$look"
}

# problems <log> <pattern>: matching lines, shortened, at most a few.
problems() { grep -E "$2" "$1" | tr -d '\r' | cut -c1-300 | head -n 8 | sed 's/^/    /'; }

# ---- steps -----------------------------------------------------------------------------

# tree_check: sets head (full hash), t_ok, t_tracked (changed tracked files), t_loadable (new
# files Godot would load), t_other (other new files), t_block (the two that block) and
# t_text (what to print).
tree_check() {
	local out
	head=$(git rev-parse HEAD 2>/dev/null) || head="unknown"
	t_ok=1 t_tracked=0 t_loadable=0 t_other=0
	out=$(git status --porcelain --untracked-files=all 2>/dev/null) || t_ok=0
	if [ $t_ok = 1 ]; then
		t_tracked=$(printf '%s\n' "$out" | grep -v '^??' | grep -c .)
		t_loadable=$(printf '%s\n' "$out" | grep -ciE '^\?\? .*\.(gd|tscn|tres|res|scn|json|csv|cfg|gdshader|gdshaderinc|png|jpg|jpeg|webp|svg|glb|gltf|obj|ogg|wav|mp3|ttf|otf|woff2?)"?$')
		t_other=$(($(printf '%s\n' "$out" | grep -c '^??') - t_loadable))
	fi
	t_block=$((t_tracked + t_loadable))
	if [ $t_ok = 0 ] || [ "$head" = unknown ]; then
		t_text="tree state unknown (git did not answer)"
	elif [ $((t_block + t_other)) -eq 0 ]; then
		t_text="tree clean"
	else
		t_text="$((t_block + t_other)) changed file$([ $((t_block + t_other)) -eq 1 ] || echo s) ($t_tracked tracked, $t_loadable new files Godot loads, $t_other other new files)"
	fi
}

tree_check
start_head=$head start_text=$t_text start_block=$t_block start_ok=$t_ok
total=$(ls tests/test_*.gd | wc -l | tr -d ' ')
[ -z "$only" ] || echo "SUBSET, NOT A FULL GATE: only test files matching $only"
echo "commit $head, $t_text, Godot $version, $jobs job(s)$([ $wait_for_memory = 1 ] && echo ', waiting for memory on')"
echo "logs in $run"

start import "$STEP_LIMIT_S" --editor --import
wait "${pid_of[import]}"
code=$?
unset "pid_of[import]"
if [ $code -ne 0 ] || grep -qE 'ERROR|WARNING' "$run/import.log"; then
	line import FAILED "exit $code, see import.log"
	problems "$run/import.log" 'ERROR|WARNING'
	echo "GATE RED"
	exit 1
fi
# Checked before any game code runs.
ls -d "$run"/user/import/[Gg]odot/app_userdata >/dev/null 2>&1 ||
	stop "Godot did not use its private folder ($run/user/import), so the gate stopped to keep your saves safe"
line import ok ""

if "$python" tools/check_sp811.py >"$run/sp811.log" 2>&1 && grep -q ' 0 problem(s)' "$run/sp811.log"; then
	line "SP 811" ok ""
else
	failed=1
	line "SP 811" FAILED "see sp811.log"
	problems "$run/sp811.log" .
fi

# The parts of a full run: each test file goes to the part with the fewest bytes so far.
parts=("")
if [ -z "$only" ] && [ "$jobs" -gt 1 ]; then
	mapfile -t parts < <(wc -c tests/test_*.gd | grep -v ' total$' | sort -rn | awk -v n="$jobs" '
		{ least = 1; for (i = 2; i <= n; i++) if (bytes[i] < bytes[least]) least = i
		  bytes[least] += $1; sub(".*/", "", $2); names[least] = names[least] (names[least] ? "," : "") $2 }
		END { for (i = 1; i <= n; i++) if (names[i]) print names[i] }')
elif [ -n "$only" ]; then
	parts=("$only")
fi

looks=(cute classic)
look_number() { [ "$1" = cute ] && echo 1 || echo 0; }
for look in "${looks[@]}"; do
	start "boot-$look" "$STEP_LIMIT_S" --quit-after 120 -- "cute_look=$(look_number "$look")"
done
for look in "${looks[@]}"; do
	log="$run/boot-$look.log"
	wait "${pid_of[boot-$look]}"
	code=$?
	unset "pid_of[boot-$look]"
	if [ $code -eq 0 ] && ! grep -qiE 'error|warning' "$log"; then
		line "boot, $look" ok ""
	else
		failed=1
		line "boot, $look" FAILED "exit $code, see boot-$look.log"
		problems "$log" '[Ee][Rr][Rr][Oo][Rr]|[Ww][Aa][Rr][Nn][Ii][Nn][Gg]'
	fi
done

# Both looks are queued at once, so a free job never waits for the other look to end.
for look in "${looks[@]}"; do
	for i in "${!parts[@]}"; do
		start_tests "tests-$look-$((i + 1))" "$(look_number "$look")" ${parts[$i]:+"--only=${parts[$i]}"}
	done
done

for look in "${looks[@]}"; do
	pass=0 fail=0 files=0 word=ok notes=""
	: >"$run/failed-$look.txt"
	for i in "${!parts[@]}"; do
		name="tests-$look-$((i + 1))"
		log="$run/$name.own.log"
		wait "${pid_of[$name]}" 2>/dev/null
		code=$?
		unset "pid_of[$name]"
		[ -f "$log" ] || : >"$log"
		tr -d '\r' <"$log" | grep '^FAIL ' >>"$run/failed-$look.txt"
		# "Tests: <n> passed, <n> failed", and "SUBSET RUN: <n> of <n> test files".
		read -r _ p _ f _ < <(tr -d '\r' <"$log" | grep '^Tests: ' | tail -n 1) || p=""
		read -r _ _ ran _ < <(tr -d '\r' <"$log" | grep '^SUBSET RUN: ' | tail -n 1) || ran=$total
		if [ -z "$p" ]; then
			word=INCOMPLETE
			notes+="    $name stopped before its \"Tests:\" line (exit $code), see $name.log"$'\n'
			continue
		fi
		pass=$((pass + p)) fail=$((fail + f)) files=$((files + ran))
		if [ "$code" -ne 0 ] || [ "$f" -ne 0 ]; then
			[ $word = INCOMPLETE ] || word=FAILED
			[ "$f" -ne 0 ] || notes+="    $name exited $code although no test failed, see $name.log"$'\n'
		fi
	done
	# A pass needs results from every test file.
	if [ $((pass + fail)) -eq 0 ] || { [ -z "$only" ] && [ "$files" -ne "$total" ]; }; then
		word=INCOMPLETE
	fi
	line "tests, $look" $word "$pass passed, $fail failed, $files of $total files"
	printf '%s' "$notes"
	cut -c1-300 "$run/failed-$look.txt" | head -n $MAX_NAMES | sed 's/^/    /'
	more=$(($(wc -l <"$run/failed-$look.txt") - MAX_NAMES))
	[ $more -le 0 ] || echo "    and $more more, see failed-$look.txt"
	case $word in FAILED) failed=1 ;; INCOMPLETE) incomplete=1 ;; esac
done

# ---- result ----------------------------------------------------------------------------

echo "took $((SECONDS / 60)) min $((SECONDS % 60)) s, logs in $run"
tree_check
echo "commit $head"
echo "$t_text"
git status --porcelain --untracked-files=all 2>/dev/null | cut -c1-200 | head -n 10 | sed 's/^/    /'
tree_bad=0
if [ $start_ok = 0 ] || [ $t_ok = 0 ] || [ "$head" = unknown ] || [ $t_block -ne 0 ] || [ "$head" != "$start_head" ]; then
	tree_bad=1
	[ "$head" = "$start_head" ] || echo "the commit changed during the run (it started at $start_head)"
	[ "$t_text" = "$start_text" ] || echo "the tree changed during the run (it started as: $start_text)"
fi
subset="${only:+ (SUBSET, NOT A FULL GATE)}"
if [ $incomplete -ne 0 ]; then echo "GATE INCOMPLETE$subset"; exit 3; fi
if [ $failed -ne 0 ]; then echo "GATE RED$subset"; exit 1; fi
if [ $tree_bad -ne 0 ]; then
	echo "GATE PASSED ON A CHANGED TREE$subset. Nothing failed, but this is not the commit above. Exit 5."
	exit 5
fi
if [ -n "$only" ]; then echo "SUBSET PASSED. THIS IS NOT A FULL GATE. Exit 4, not 0."; exit 4; fi
echo "GATE GREEN"
