#!/usr/bin/env bash
# Runs named test files on GitHub for a branch or commit that is already pushed.
#   tools/ci_try.sh <ref> <test list> [--wait]
#   tools/ci_try.sh feat/my-slice test_lower_gallery,test_art* --wait
# It pushes a throwaway ci/try-* branch: the CI files plus .github/ci-only.txt. --wait also prints
# the report, removes that branch and exits 1 unless everything passed.
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ( $# -eq 3 && "$3" != "--wait" ) ]]; then
  sed -n '2,6p' "$0"
  exit 2
fi
ref="$1"
tests="$2"
wait_for_it="${3:-}"
cd "$(dirname "$0")/.."

[[ "$ref" =~ ^[A-Za-z0-9_][A-Za-z0-9._/-]*$ ]] || { echo "That ref has characters that are not allowed."; exit 2; }
[[ "$tests" =~ ^[A-Za-z0-9_.*?,\ ]+$ ]] || { echo "That test list has characters that are not allowed."; exit 2; }
if [[ ! "$ref" =~ ^[0-9a-f]{40}$ ]]; then
  git ls-remote --exit-code origin "refs/heads/$ref" "refs/tags/$ref" > /dev/null || { echo "$ref is not on GitHub. Push it first."; exit 2; }
fi

# The CI files to run with: main's once it has them. CI_BASE picks another commit.
git fetch -q origin
base="${CI_BASE:-}"
if [[ -z "$base" ]]; then
  base=origin/main
  git grep -q "ci-only.txt" "$base" -- .github/workflows 2> /dev/null || base=origin/feat/github-tests
fi

index="$(mktemp -u)"
trap 'rm -f "$index"' EXIT
GIT_INDEX_FILE="$index" git read-tree "$base"
blob="$(printf '%s\n%s\n' "$ref" "$tests" | git hash-object -w --stdin)"
GIT_INDEX_FILE="$index" git update-index --add --cacheinfo "100644,$blob,.github/ci-only.txt"
tree="$(GIT_INDEX_FILE="$index" git write-tree)"
commit="$(git commit-tree "$tree" -p "$base" -m "Test run: $tests at $ref")"
branch="ci/try-$(date +%m%d-%H%M%S)-$RANDOM"
git push -q origin "$commit:refs/heads/$branch"

id=""
for _ in $(seq 30); do
  id="$(gh run list --branch "$branch" --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
  [[ -n "$id" ]] && break
  sleep 4
done
[[ -n "$id" ]] || { echo "No run showed up for $branch."; exit 1; }
echo "Run: $(gh run view "$id" --json url --jq .url)"
if [[ "$wait_for_it" != "--wait" ]]; then
  echo "When it is done, remove its branch: git push origin --delete $branch"
  exit 0
fi

while [[ "$(gh run view "$id" --json status --jq .status)" != "completed" ]]; do
  sleep 60
done
out="$(mktemp -d)"
if gh run download "$id" -n times -D "$out" > /dev/null 2>&1 && [[ -f "$out/ci_report.txt" ]]; then
  cat "$out/ci_report.txt"
else
  echo "No report. The end of what failed:"
  gh run view "$id" --log-failed | tail -15 | cut -c1-300
fi
rm -rf "$out"
git push -q origin --delete "$branch"
[[ "$(gh run view "$id" --json conclusion --jq .conclusion)" == "success" ]]
