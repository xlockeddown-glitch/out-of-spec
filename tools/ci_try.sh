#!/usr/bin/env bash
# Runs named test files on GitHub for a branch or commit that is already pushed.
#   tools/ci_try.sh <ref> <test list> [--wait]
#   tools/ci_try.sh feat/my-slice test_lower_gallery,test_art* --wait
# It pushes a throwaway ci/try-* branch: the CI files plus .github/ci-only.txt. --wait also prints
# the report and removes that branch.
# Exit: 0 passed (or started), 1 the run failed, 2 bad request, 3 GitHub or setup trouble.
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ( $# -eq 3 && "$3" != "--wait" ) ]]; then
  sed -n '2,7p' "$0"
  exit 2
fi
ref="$1"
tests="$2"
wait_for_it="${3:-}"
cd "$(dirname "$0")/.."

[[ "$ref" =~ ^[A-Za-z0-9_][A-Za-z0-9._/-]*$ ]] || { echo "That ref has characters that are not allowed."; exit 2; }
[[ "$tests" =~ ^[A-Za-z0-9_.*?,\ ]+$ ]] || { echo "That test list has characters that are not allowed."; exit 2; }

index=""
branch=""
pushed=""
cleanup() {
  if [[ -n "$index" ]]; then rm -f "$index"; fi
  if [[ -n "$pushed" ]]; then
    git push -q origin --delete "$branch" || echo "Could not remove $branch: git push origin --delete $branch"
  fi
}
trap cleanup EXIT
trap 'exit 3' ERR INT TERM HUP

# The exact commit is fixed here, so a branch that moves later cannot change what was tested.
if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
  sha="$ref"
else
  found="$(git ls-remote origin "refs/heads/$ref" "refs/tags/$ref" "refs/tags/$ref^{}")"
  sha="$(awk -v r="refs/heads/$ref" '$2 == r {print $1}' <<< "$found")"
  if [[ -n "$sha" ]]; then
    here="$(git rev-parse -q --verify "refs/heads/$ref" || true)"
    [[ -z "$here" || "$here" == "$sha" ]] || echo "Warning: your local $ref is at $here, not what is on GitHub."
  else
    sha="$(awk -v r="refs/tags/$ref" '$2 == r "^{}" {c = $1} $2 == r {t = $1} END {print c ? c : t}' <<< "$found")"
  fi
  [[ -n "$sha" ]] || { echo "$ref is not on GitHub. Push it first."; exit 2; }
fi
echo "Testing commit $sha ($ref)"

# The CI files to run with: main's once it has them. CI_BASE picks another commit.
# Worktrees share remote refs, so fetches running at once can collide: try a few times.
for try in 1 2 3 4 5; do
  git fetch -q origin && break
  [[ "$try" != 5 ]] || { echo "Could not fetch from GitHub."; exit 3; }
  sleep $((try * 2 + RANDOM % 3))
done
base="${CI_BASE:-}"
if [[ -z "$base" ]]; then
  base=origin/main
  git grep -q "ci-only.txt" "$base" -- .github/workflows 2> /dev/null || base=origin/feat/github-tests
fi

index="$(mktemp -u)"
GIT_INDEX_FILE="$index" git read-tree "$base"
blob="$(printf '%s\n%s\n' "$sha" "$tests" | git hash-object -w --stdin)"
GIT_INDEX_FILE="$index" git update-index --add --cacheinfo "100644,$blob,.github/ci-only.txt"
tree="$(GIT_INDEX_FILE="$index" git write-tree)"
commit="$(git commit-tree "$tree" -p "$base" -m "Test run: $tests at $ref ($sha)")"
branch="ci/try-$(date +%m%d-%H%M%S)-$$-$RANDOM"
git push -q origin "$commit:refs/heads/$branch"
pushed=1

id=""
for _ in $(seq 30); do
  id="$(gh run list --branch "$branch" --limit 1 --json databaseId --jq '.[0].databaseId // empty' || true)"
  [[ -n "$id" ]] && break
  sleep 4
done
[[ -n "$id" ]] || { echo "No run showed up for $branch."; exit 3; }
url="$(gh run view "$id" --json url --jq .url || echo "run $id")"
echo "Run: $url"
if [[ "$wait_for_it" != "--wait" ]]; then
  pushed=""
  echo "When it is done, remove its branch: git push origin --delete $branch"
  exit 0
fi

SECONDS=0
while [[ "$(gh run view "$id" --json status --jq .status || true)" != "completed" ]]; do
  (( SECONDS < 7200 )) || { echo "Gave up after 2 hours: $url"; exit 3; }
  sleep 60
done
out="$(mktemp -d)"
if gh run download "$id" -n times -D "$out" > /dev/null 2>&1 && [[ -f "$out/ci_report.txt" ]]; then
  cat "$out/ci_report.txt"
else
  echo "No report. The end of what failed:"
  gh run view "$id" --log-failed | tail -15 | cut -c1-300 || true
fi
rm -rf "$out"
conclusion="$(gh run view "$id" --json conclusion --jq .conclusion)"
if [[ "$conclusion" == "success" ]]; then exit 0; fi
exit 1
