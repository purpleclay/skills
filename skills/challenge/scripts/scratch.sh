#!/usr/bin/env bash
# Scratch space for /challenge. A run finding is a patch against the head commit plus a command.
# This script makes the copies of the head commit that reviewers experiment in, saves what a
# reviewer changed as the finding's patch, and replays that patch on a clean copy to check it.
#
# Run from the checkout under review:
#   scratch.sh open [base]             check there is something to review, then print the review
#                                      directory, the base commit and the head commit
#
# Run every other command from the copy of this script that `open` leaves in the review directory:
#   scratch.sh new                     print a fresh copy of the head commit
#   scratch.sh save <lens> [copy]      print a new finding directory. finding.md is read from
#                                      stdin, and patch.diff is what changed in the copy
#   scratch.sh replay <finding-dir>    apply the finding's patch to a fresh copy, run its command
#                                      with bash, and print whether the result is the one it
#                                      expects. The command has 570 seconds
#   scratch.sh drop <copy>             remove a copy
#   scratch.sh close                   remove every copy and keep the findings
#
# The review directory sits outside the checkout and holds its own clone, with no remote. Every
# copy is a worktree of that clone, so nothing git does in one can reach the engineer's repository.
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd -P)

new() {
  local wt
  wt=$(mktemp -d "$root/wt/XXXXXX")
  git -C "$root/repo" worktree add --quiet --detach "$wt" HEAD
  echo "$wt"
}

# copy <dir>: stops unless the directory is a copy this script made. A reviewer names the
# directory, and the script stages and removes files in it.
copy() {
  case $(cd "$1" && pwd -P) in
  "$root"/wt/*) ;;
  *)
    echo "not a scratch copy: $1" >&2
    exit 2
    ;;
  esac
}

# remove <dir>...: some build caches are written read-only, and a test can leave a directory
# behind that nobody can read.
remove() {
  chmod -R u+rwX "$@" 2>/dev/null || true
  rm -rf "$@"
}

drop() {
  copy "$1"
  remove "$1"
  git -C "$root/repo" worktree prune
}

# limit <seconds> <command>: ends the command and everything it started, and returns 124. It is
# the reproducer's, because `timeout` is missing on some machines.
limit() {
  if command -v timeout >/dev/null 2>&1; then
    timeout -k 5 "$@"
  else
    perl -e 'my $t = shift; my $pid = fork // die "fork: $!"; if (!$pid) { setpgrp(0, 0); exec @ARGV or exit 127 } $SIG{ALRM} = sub { kill "TERM", -$pid; sleep 1; kill "KILL", -$pid; exit 124 }; alarm $t; waitpid $pid, 0; exit($? & 127 ? 128 + ($? & 127) : $? >> 8)' "$@"
  fi
}

# field <name> <finding-dir>: a field of the finding, without the backticks, trailing spaces or
# carriage return a reviewer may leave on it.
field() {
  sed -n "s/^$1: *//p" "$2/finding.md" | head -n 1 | tr -d '\r' | sed -e 's/[[:space:]]*$//' -e 's/^`\(.*\)`$/\1/'
}

# default_base: the default branch, as the remote has it where it can be found. A local main may
# be well behind the branch the work was cut from.
default_base() {
  git symbolic-ref --quiet --short refs/remotes/origin/HEAD && return
  local branch
  for branch in origin/main origin/master main master; do
    if git rev-parse --verify --quiet "$branch^{commit}" >/dev/null; then
      echo "$branch"
      return
    fi
  done
  return 1
}

case "${1:-}" in
open)
  if [ -n "$(git status --porcelain)" ]; then
    echo "uncommitted changes:" >&2
    git status --porcelain >&2
    exit 4
  fi
  base=${2:-}
  if [ -z "$base" ] && ! base=$(default_base); then
    echo "no default branch found: name a base" >&2
    exit 2
  fi
  head=$(git rev-parse HEAD)
  base=$(git merge-base "$base" HEAD)
  if [ "$base" = "$head" ]; then
    echo "no commits to review" >&2
    exit 5
  fi
  # The clone has no remote to fetch from, so a copy would lack LFS files, submodules and any
  # object a partial clone has not fetched, and the check command would fail in every copy.
  if git config --get-regexp '^(extensions\.partialclone|remote\..*\.promisor)$' >/dev/null ||
    [ -n "$(git ls-tree -r --full-tree HEAD | grep '^160000 ')" ] ||
    git grep -q 'filter=lfs' HEAD -- ':(top)*.gitattributes'; then
    echo "cannot review a repository that uses Git LFS or submodules, or is a partial clone: a scratch copy would lack those files" >&2
    exit 6
  fi
  # Two steps, so that a failed mktemp stops here and is never resolved to the current directory.
  dir=$(mktemp -d)
  dir=$(cd "$dir" && pwd -P)
  # Its own object files, so removing the clone cannot touch the engineer's.
  git clone --quiet --bare --no-hardlinks "$(git rev-parse --path-format=absolute --git-common-dir)" "$dir/repo"
  git -C "$dir/repo" remote remove origin
  git -C "$dir/repo" update-ref --no-deref HEAD "$head"
  mkdir "$dir/wt" "$dir/findings"
  cp "$0" "$root/../rules.md" "$dir/"
  echo "review: $dir"
  echo "base: $base"
  echo "head: $head"
  ;;
new)
  new
  ;;
save)
  lens=${2:?lens}
  [ -z "${3:-}" ] || copy "$3"
  dir=$(mktemp -d "$root/findings/$lens.XXXXXX")
  cat >"$dir/finding.md"
  if [ -n "${3:-}" ]; then
    git -C "$3" add -A
    git -C "$3" diff --cached --binary "$(git -C "$root/repo" rev-parse HEAD)" >"$dir/patch.diff"
  fi
  echo "$dir"
  ;;
replay)
  dir=${2:?finding directory}
  command=$(field command "$dir")
  expect=$(field expect "$dir" | tr '[:upper:]' '[:lower:]')
  wt=
  status=1
  if [ "$expect" != pass ] && [ "$expect" != fail ]; then
    verdict="dropped: expect must be pass or fail"
  elif [ -z "$command" ]; then
    verdict="dropped: no command"
  elif [ "$expect" = pass ] && [ ! -s "$dir/patch.diff" ]; then
    # With nothing deleted or broken, the command passes on the head commit as it is.
    verdict="dropped: no patch"
  else
    wt=$(new)
    if [ -s "$dir/patch.diff" ] && ! git -C "$wt" apply "$dir/patch.diff" 2>"$dir/replay.log"; then
      verdict="dropped: patch no longer applies" status=3
    else
      code=0
      (cd "$wt" && limit "${CHALLENGE_REPLAY_LIMIT:-570}" bash -c "$command") >"$dir/replay.log" 2>&1 || code=$?
      case $code in
      0) got=pass ;;
      # 137 is a command that had to be killed after its time ran out.
      124 | 137) got="timed out" ;;
      126 | 127) got="command could not run" ;;
      *) got=fail ;;
      esac
      if [ "$got" = "$expect" ]; then
        verdict="kept: expected $expect, got $got" status=0
      elif [ "$got" = pass ] || [ "$got" = fail ]; then
        verdict="dropped: expected $expect, got $got"
      else
        verdict="dropped: $got"
      fi
    fi
  fi
  # The verdict is written before the copy goes, so a copy that will not go cannot lose it.
  echo "$verdict" | tee "$dir/replay"
  [ -z "$wt" ] || drop "$wt"
  exit "$status"
  ;;
drop)
  drop "${2:?copy}"
  ;;
close)
  remove "$root/repo" "$root/wt"
  ;;
*)
  sed -n '2,21s/^# \{0,1\}//p' "$0" >&2
  exit 2
  ;;
esac
