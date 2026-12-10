#!/usr/bin/env bash
# Tests skills/challenge/scripts/scratch.sh against a throwaway repository. No model is involved,
# so it is free to run: `bash evals/challenge/scratch_test.sh`. Prints "ok" when every check passes.
set -euo pipefail

script=$(cd "$(dirname "$0")/../../skills/challenge/scripts" && pwd)/scratch.sh
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
trap 'chmod -R u+rwX "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT
# Every review directory lands under $tmp, so the trap removes it.
export TMPDIR=$tmp/tmp
mkdir "$TMPDIR"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}
commit() { git -c commit.gpgsign=false -c user.name=test -c user.email=test@example.invalid commit -qm "$1"; }
# status <command>: the command's exit status, with its output thrown away.
status() {
  local s=0
  "$@" >/dev/null 2>&1 || s=$?
  echo "$s"
}
# claim <lens> <command line> <expect line> [copy]: saves a run finding and prints its directory.
claim() { printf '# Claim\nlens: %s\nproof: run\nwhere: greet:1\n%s\n%s\n' "$1" "$2" "$3" | bash "$own" save "$1" ${4:+"$4"}; }
# verdict <finding-dir>: replays the finding and prints its verdict.
verdict() {
  bash "$own" replay "$1" >/dev/null 2>&1 || true
  cat "$1/replay"
}

# A project whose check passes while `greet` prints hello, with one commit on a branch to review.
mkdir "$tmp/project" && cd "$tmp/project"
git init -q -b main
printf '#!/bin/sh\necho hello\n' >greet
printf '#!/bin/sh\n[ "$(sh greet)" = hello ]\n' >check
git add . && commit initial
[ "$(status bash "$script" open)" = 5 ] || fail "open reviews a branch with no commits of its own"

git checkout -q -b feature
echo "# says hello" >>greet
git add . && commit "comment greet"
base=$(git rev-parse main) head=$(git rev-parse HEAD)

echo scratch >untracked
[ "$(status bash "$script" open)" = 4 ] || fail "open reviews a working tree with uncommitted changes"
rm untracked

out=$(bash "$script" open)
review=$(sed -n 's/^review: //p' <<<"$out")
[ -d "$review" ] || fail "open prints no review directory"
case $review in "$tmp/project"*) fail "the review directory is inside the checkout" ;; esac
[ "$(sed -n 's/^base: //p' <<<"$out")" = "$base" ] || fail "open's base is not the merge base with main"
[ "$(sed -n 's/^head: //p' <<<"$out")" = "$head" ] || fail "open's head is not HEAD"
[ -f "$review/rules.md" ] || fail "open leaves no rules for the reviewers"
[ "$(status env TMPDIR="$tmp/gone" bash "$script" open)" != 0 ] && [ -z "$(git status --porcelain)" ] || fail "open works in the checkout when it cannot make a directory"
own="$review/scratch.sh"

# A base the engineer names, here HEAD itself, leaves nothing to review.
[ "$(status bash "$script" open HEAD)" = 5 ] || fail "open ignores a named base"

# A reviewer's scratch copy is the head commit, and nothing git does there reaches the checkout.
wt=$(bash "$own" new)
[ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || fail "a scratch copy is not at the head commit"
git -C "$wt" stash list >/dev/null && git -C "$wt" branch -q stray

# A true claim: greet's comment can go and the check still passes.
printf '#!/bin/sh\necho hello\n' >"$wt/greet"
kept=$(printf '# Comment restates the code\nlens: lean\nproof: run\nwhere: greet:3\ncommand: `sh check`\nexpect: pass\n\nThe comment can go.\n' | bash "$own" save lean "$wt")
grep -q '^-# says hello' "$kept/patch.diff" || fail "save keeps no patch of what the reviewer changed"
[ "$(status bash "$own" drop "$tmp/project")" = 2 ] && [ -f "$tmp/project/greet" ] || fail "drop removes a directory that is not a scratch copy"
mkdir "$wt/locked" && chmod 000 "$wt/locked"
bash "$own" drop "$wt"
[ ! -e "$wt" ] || fail "drop leaves a copy that holds an unreadable directory"
echo "# edited since open" >>greet
[ "$(status bash "$own" save lean "$tmp/project" </dev/null)" = 2 ] && git diff --cached --quiet || fail "save stages what is in a directory that is not a scratch copy"
git checkout -q greet
[ "$(status bash "$own" replay "$kept")" = 0 ] || fail "a claim that replays is not kept"
grep -q '^kept: expected pass, got pass$' "$kept/replay" || fail "replay records no verdict for a kept claim"

# A false claim: breaking greet is said to pass the check, and it does not.
wt=$(bash "$own" new)
printf '#!/bin/sh\necho goodbye\n' >"$wt/greet"
dropped=$(printf '# Nothing checks the greeting\nlens: tests\nproof: run\nwhere: greet:2\ncommand: sh check\nexpect: pass\n\nNo test fails.\n' | bash "$own" save tests "$wt")
bash "$own" drop "$wt"
[ "$(status bash "$own" replay "$dropped")" = 1 ] || fail "a claim that does not replay is kept"
grep -q '^dropped: expected pass, got fail$' "$dropped/replay" || fail "replay records no verdict for a dropped claim"

# A patch that no longer applies to the head commit.
stale=$(printf '# Stale\nlens: lean\nproof: run\nwhere: greet:1\ncommand: sh check\nexpect: pass\n' | bash "$own" save lean)
sed 's/says hello/says something else/' "$kept/patch.diff" >"$stale/patch.diff"
[ "$(status bash "$own" replay "$stale")" = 3 ] || fail "a patch that no longer applies is replayed"
grep -q '^dropped: patch no longer applies$' "$stale/replay" || fail "replay records no verdict for a stale patch"

# A claim proves nothing when its command never ran, or when a deletion has no patch to delete with.
[ "$(verdict "$(claim lean 'command: sh check' 'expect: pass')")" = "dropped: no patch" ] || fail "a deletion with no patch is kept"
[ "$(verdict "$(claim defect '**command:** sh check' 'expect: fail')")" = "dropped: no command" ] || fail "a claim with no command is kept"
[ "$(verdict "$(claim defect 'command: ./missing' 'expect: fail')")" = "dropped: command could not run" ] || fail "a command that could not run is kept as a failure"
[ "$(verdict "$(claim defect 'command: sh check' 'expect: maybe')")" = "dropped: expect must be pass or fail" ] || fail "a claim that expects neither pass nor fail is replayed"
[ "$(CHALLENGE_REPLAY_LIMIT=1 verdict "$(claim defect 'command: sleep 30' 'expect: fail')")" = "dropped: timed out" ] || fail "a command that hangs is not stopped"

# The command is run by bash, and stray spaces or capitals in expect do not drop a true claim.
wt=$(bash "$own" new)
printf '#!/bin/sh\necho hello\n' >"$wt/greet"
loose=$(claim lean 'command: [ "${BASH##*/}" = bash ] && sh check' $'expect: Pass \r' "$wt")
[ "$(verdict "$loose")" = "kept: expected pass, got pass" ] || fail "a true claim is dropped over a bash command or the spelling of expect"

# A quote finding has no patch and is never replayed.
cite=$(printf '# Quoted\nlens: spec\nproof: cite\nwhere: greet:2\n\nQuoted lines.\n' | bash "$own" save spec)
[ ! -e "$cite/patch.diff" ] || fail "a quote finding is saved with a patch"

# Closing removes every scratch copy and keeps the findings.
wt=$(bash "$own" new)
mkdir "$wt/locked" && chmod 000 "$wt/locked"
bash "$own" close
bash "$own" close || fail "close fails when there is nothing left to remove"
[ ! -e "$review/repo" ] && [ ! -e "$review/wt" ] || fail "close leaves scratch copies behind"
[ -f "$kept/finding.md" ] && [ -f "$kept/patch.diff" ] || fail "close removes the findings"

# The checkout is as it was found.
[ -z "$(git status --porcelain)" ] || fail "the checkout has changes"
[ "$(git rev-parse --abbrev-ref HEAD)" = feature ] && [ "$(git rev-parse HEAD)" = "$head" ] || fail "the checkout moved"
[ "$(git worktree list | wc -l)" -eq 1 ] || fail "a worktree is registered in the checkout"
[ "$(git for-each-ref | wc -l)" -eq 2 ] || fail "the checkout gained a ref"

# /implement fixes a finding and replays it from a second review, opened on the new commit after
# the first was closed. It reads three verdicts there: the opposite of what the finding expected,
# a patch that no longer applies, and kept for a finding the fix missed.
fixed=$(claim defect 'command: ! grep -q "says hello" greet' 'expect: fail')
missed=$(claim defect 'command: ! grep -q "echo hello" greet' 'expect: fail')
printf '#!/bin/sh\necho hello\n' >greet
git add . && commit "drop the comment"
second=$(bash "$script" open | sed -n 's/^review: //p')
[ "$(status bash "$second/scratch.sh" replay "$fixed")" = 1 ] && grep -q '^dropped: expected fail, got pass$' "$fixed/replay" || fail "a second review does not show that a finding is fixed"
[ "$(status bash "$second/scratch.sh" replay "$kept")" = 3 ] && grep -q '^dropped: patch no longer applies$' "$kept/replay" || fail "a second review applies a patch that the fix made stale"
[ "$(status bash "$second/scratch.sh" replay "$missed")" = 0 ] && grep -q '^kept: expected fail, got fail$' "$missed/replay" || fail "a second review loses a finding that the fix missed"
bash "$second/scratch.sh" close

# With no origin/HEAD, the base is the remote branch the work was cut from, before a local main
# that is behind it.
mkdir "$tmp/behind" && cd "$tmp/behind"
git init -q -b main
echo 1 >f && git add . && commit one
git checkout -q -b feature
echo 2 >f && git add . && commit two
git update-ref refs/remotes/origin/main HEAD
echo 3 >f && git add . && commit three
[ "$(bash "$script" open | sed -n 's/^base: //p')" = "$(git rev-parse origin/main)" ] || fail "open takes a stale local main as the base"

# A scratch copy of a repository that uses Git LFS or submodules would lack files, so open stops.
mkdir "$tmp/lfs" && cd "$tmp/lfs"
git init -q -b main
echo 1 >f && git add . && commit one
git checkout -q -b feature
echo '*.png filter=lfs diff=lfs merge=lfs -text' >.gitattributes && mkdir docs && echo 1 >docs/f && git add . && commit two
[ "$(status bash "$script" open)" = 6 ] || fail "open reviews a repository that uses Git LFS"
# The checks cover the whole repository, wherever in it the review starts.
[ "$(cd docs && status bash "$script" open)" = 6 ] || fail "open reviews a repository that uses Git LFS, from a subdirectory"

mkdir "$tmp/sub" && cd "$tmp/sub"
git init -q -b main
echo 1 >f && git add . && commit one
git checkout -q -b feature
mkdir -p vendor/lib docs && echo 1 >docs/f && git add . && git update-index --add --cacheinfo "160000,$(git rev-parse HEAD),vendor/lib" && commit two
[ "$(status bash "$script" open)" = 6 ] || fail "open reviews a repository that has submodules"
[ "$(cd docs && status bash "$script" open)" = 6 ] || fail "open reviews a repository that has submodules, from a subdirectory"

# A partial clone lacks objects that only its remote can supply.
mkdir "$tmp/whole" && cd "$tmp/whole"
git init -q -b main
echo 1 >f && git add . && commit one
git config uploadpack.allowFilter true
git clone -q --filter=blob:none "file://$tmp/whole" "$tmp/partial" && cd "$tmp/partial"
git checkout -q -b feature
echo 2 >f && git add . && commit two
[ "$(status bash "$script" open)" = 6 ] || fail "open reviews a partial clone"

echo ok
