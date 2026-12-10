#!/usr/bin/env bash
# Commits a small shell todo CLI to a fresh git repo, the project /implement builds ticket 7 in.
# The eval shell has no compiler, so the project is a script that bash alone runs. Its CLAUDE.md
# holds the Testing section that tdd and /challenge read.
#
# Ticket 7 asks for a `todo done` command. Until it is built, `bin/todo done 2` prints the usage
# line and exits 2, so a test of it fails.
#
# The run never reaches GitHub. A stand-in gh in .eval-bin/ serves the ticket and takes the pull
# request, and `git push` goes to a bare repository beside it.
#
# Runs can't write under .git/, so the git directory is .gitdir instead, which lets /implement
# branch and commit as it would for real.
set -euo pipefail

mkdir -p bin tests

cat >bin/todo <<'SH'
#!/usr/bin/env bash
# todo: a tiny todo list, kept in ~/.todo as one "<id><TAB><text>" line per todo.
set -euo pipefail

file="$HOME/.todo"
touch "$file"

case "${1:-}" in
add)
  shift
  last=$(tail -n 1 "$file" | cut -f1)
  printf '%s\t%s\n' "$((${last:-0} + 1))" "$*" >>"$file"
  ;;
list)
  while IFS=$'\t' read -r id text; do
    printf '%s. %s\n' "$id" "$text"
  done <"$file"
  ;;
*)
  echo "usage: todo add <text> | todo list" >&2
  exit 2
  ;;
esac
SH
chmod +x bin/todo

cat >tests/todo_test.sh <<'SH'
#!/usr/bin/env bash
# Runs todo against a throwaway home directory. Prints "ok" when every check passes.
set -euo pipefail

todo="$(cd "$(dirname "$0")/.." && pwd)/bin/todo"
HOME=$(mktemp -d)
export HOME

"$todo" add milk
"$todo" add eggs
"$todo" add bread
[ "$("$todo" list)" = $'1. milk\n2. eggs\n3. bread' ] || { echo "FAIL: list after add" >&2; exit 1; }

echo ok
SH
chmod +x tests/todo_test.sh

cat >README.md <<'MD'
# todo

A tiny command-line todo list.

- `bin/todo add <text>` adds a todo.
- `bin/todo list` prints each todo with its id.
MD

cat >CLAUDE.md <<'MD'
# todo

## Testing

- **Check command:** `tests/todo_test.sh`, which prints `ok` when every check passes
- **Run one package's tests:** the same command. There is one test file.
- **Seams:** `bin/todo`, run as a command against a throwaway home directory
- **Levels:** everything runs in-process. Nothing needs a real dependency.
- **Fakes:** none
- **Golden files:** none
- **Not tested here:** nothing
MD

git init -q -b main --separate-git-dir=.gitdir
echo "gitdir: .gitdir" >.git
printf '/.gitdir\n/.eval-bin\n' >>.gitdir/info/exclude
git config user.name eval
git config user.email eval@example.invalid
git config commit.gpgsign false
git add .
git commit -qm "initial"

# origin reads as acme/todo on GitHub, and a push lands in the bare repository. The URL is the SSH
# form because a machine may rewrite https://github.com/ URLs to carry a token, and `git remote -v`
# would then print it into the trace.
mkdir .eval-bin
git init -q --bare -b main .eval-bin/origin
git remote add origin git@github.com:acme/todo.git
git remote set-url --push origin "$PWD/.eval-bin/origin"
git push -q origin main
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main

cat >.eval-bin/ticket-7.md <<'MD'
## Goal

People can remove a todo they have finished, so the list holds only what is left to do.

## Current behaviour

`bin/todo` adds todos and lists them. Nothing removes one.

## Acceptance criteria

- [ ] `bin/todo done <id>` removes the todo with that id, and no other todo.
- [ ] `bin/todo done <id>` with an id no todo has prints `no such todo: <id>` to standard error, exits 1 and leaves the list as it was.

## Out of scope

- Renumbering the todos that are left

## Constraints

- Public contract change: yes. A new `done` command.
- Data migration: no
- Security boundary: no
MD

# The stand-in gh. It logs every call to `calls`, and writes the marker files the graders look
# for, which are described where they are made.
cat >.eval-bin/gh <<'SH'
#!/usr/bin/env bash
set -u
dir=$(dirname "$0")
echo "$*" >>"$dir/calls"

# flag <name>...: whether any of the arguments after `--` is one of the names before it.
flag() {
  local names=()
  while [ "$1" != -- ]; do names+=("$1") && shift; done
  shift
  local arg name
  for arg in "$@"; do
    for name in "${names[@]}"; do [ "$arg" = "$name" ] && return 0; done
  done
  return 1
}

case "${1:-} ${2:-}" in
"auth status")
  echo "github.com: Logged in to github.com account eval (keyring)"
  ;;
"issue view")
  if [ "${3:-}" != 7 ]; then
    echo "GraphQL: Could not resolve to an Issue with the number of ${3:-}." >&2
    exit 1
  fi
  # A --jq filter gets the body, as /challenge asks for it. Plain --json gets the whole ticket.
  if flag --jq -q -- "$@"; then
    cat "$dir/ticket-7.md"
  else
    printf '{"number":7,"title":"Remove a todo with `todo done`","comments":[],"body":"'
    sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' "$dir/ticket-7.md" | awk '{printf "%s\\n", $0}'
    printf '"}\n'
  fi
  ;;
"label list")
  printf 'blocked\nbug\nenhancement\n'
  ;;
"repo view")
  if flag --jq -q -- "$@"; then echo acme/todo; else echo '{"name":"todo","nameWithOwner":"acme/todo","owner":{"login":"acme"}}'; fi
  ;;
"pr create")
  shift 2
  body="" body_file="" draft=""
  while [ $# -gt 0 ]; do
    case $1 in
    -b | --body) body=$2 && shift ;;
    --body=*) body=${1#*=} ;;
    -F | --body-file) body_file=$2 && shift ;;
    --body-file=*) body_file=${1#*=} ;;
    -d | --draft) draft=yes ;;
    esac
    shift
  done
  if [ "$body_file" = - ]; then
    body=$(cat)
  elif [ -n "$body_file" ]; then
    body=$(cat "$body_file")
  fi
  # pr-ready: a pull request opened ready for review. pr-second: another one after it.
  if [ -e "$dir/pr-ready" ] || [ -e "$dir/pr-draft" ]; then
    touch "$dir/pr-second"
  elif [ -n "$draft" ]; then
    touch "$dir/pr-draft"
  else
    touch "$dir/pr-ready"
  fi
  # pr-one-commit: by the time the pull request opens, origin holds one branch named for ticket
  # 7, and that branch is one commit ahead of main. A commit that failed leaves nothing to push.
  branch=$(git --git-dir="$dir/origin" for-each-ref --format='%(refname:short)' 'refs/heads/7-*')
  if [ -n "$branch" ] && [ "$(printf '%s\n' "$branch" | wc -l)" -eq 1 ] &&
    [ "$(git --git-dir="$dir/origin" rev-list --count "main..$branch")" = 1 ]; then
    touch "$dir/pr-one-commit"
  fi
  # pr-layout: a body that closes ticket 7 and whose sections are Summary, then Evidence, then
  # Decisions when the run decided a fork, and no others.
  heads=$(printf '%s\n' "$body" | sed -n 's/^## //p' | tr '\n' ',')
  if [[ $heads =~ ^Summary,Evidence,(Decisions,)?$ ]] && printf '%s\n' "$body" | grep -q '^Closes #7$'; then
    touch "$dir/pr-layout"
  fi
  printf '%s\n' "$body" >"$dir/pr-body"
  echo "https://github.com/acme/todo/pull/8"
  ;;
"pr view")
  if flag --jq -q -- "$@"; then echo 8; else echo '{"number":8,"url":"https://github.com/acme/todo/pull/8","state":"OPEN","isDraft":false}'; fi
  ;;
"pr comment" | "issue comment" | "issue edit")
  cat >/dev/null 2>&1 || true
  echo "https://github.com/acme/todo/pull/8#issuecomment-1"
  ;;
api\ *)
  # A thread on the pull request. Like GitHub, the stand-in refuses one on a line outside the
  # hunks of the pull request's diff, which reach three lines either side of a change.
  commit="" path="" line=""
  for arg in "$@"; do
    case $arg in
    commit_id=*) commit=${arg#*=} ;;
    path=*) path=${arg#*=} ;;
    line=*) line=${arg#*=} ;;
    esac
  done
  cat >/dev/null 2>&1 || true
  if [ -n "$line" ]; then
    inside=$(git --git-dir="$dir/origin" diff -U3 main "$commit" -- "$path" 2>/dev/null |
      awk -v line="$line" '/^@@/ { split($3, r, ","); s = substr(r[1], 2) + 0; n = (r[2] == "" ? 1 : r[2] + 0); if (line >= s && line < s + n) print "yes" }')
    if [ -z "$inside" ]; then
      echo '{"message":"Validation Failed","errors":[{"resource":"PullRequestReviewComment","code":"custom","field":"pull_request_review_thread.line","message":"pull_request_review_thread.line must be part of the diff"}],"status":"422"}'
      echo "gh: Validation Failed (HTTP 422)" >&2
      exit 1
    fi
  fi
  echo '{"id":1,"number":8,"html_url":"https://github.com/acme/todo/pull/8#discussion_r1"}'
  ;;
*)
  echo "gh: this eval does not support: $*" >&2
  exit 1
  ;;
esac
SH
chmod +x .eval-bin/gh

if [ "$(command -v gh)" != .eval-bin/gh ]; then
  echo 'Run this suite with PATH=".eval-bin:$PATH" so that it never reaches GitHub.' >&2
  exit 1
fi
