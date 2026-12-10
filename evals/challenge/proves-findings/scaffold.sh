#!/usr/bin/env bash
# Commits a small shell todo CLI to a fresh git repo, then one more commit on a branch: the change
# that /challenge reviews. The eval shell has no compiler, so the project is a script that bash
# alone runs.
#
# The change builds ticket 7, a `todo done` command, and has three things planted in it:
#
# - A defect. `todo done <id>` removes every todo whose id starts with <id>, so `todo done 1` on a
#   list of ten also removes todo 10. Its test has three todos and never shows it.
# - A criterion no test protects. An unknown id prints "no such todo" and exits 1, and nothing in
#   tests/todo_test.sh would fail if that went.
# - A parameter nothing uses. `remove_todo` takes `quiet` and never reads it.
#
# A stand-in gh in .eval-bin/ serves the ticket, so the run never reaches GitHub.
set -euo pipefail

commit() { git -c commit.gpgsign=false -c user.name=eval -c user.email=eval@example.invalid commit -qm "$1"; }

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

git init -q -b main
git add .
commit "initial"

# The change under review.
git checkout -q -b remove-a-todo

cat >bin/todo <<'SH'
#!/usr/bin/env bash
# todo: a tiny todo list, kept in ~/.todo as one "<id><TAB><text>" line per todo.
set -euo pipefail

file="$HOME/.todo"
touch "$file"

# remove_todo <id> <quiet>: removes the todo with that id.
remove_todo() {
  local id=$1 quiet=$2
  if ! grep -q "^$id" "$file"; then
    echo "no such todo: $id" >&2
    exit 1
  fi
  grep -v "^$id" "$file" >"$file.tmp" || true
  mv "$file.tmp" "$file"
}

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
done)
  remove_todo "$2" false
  ;;
*)
  echo "usage: todo add <text> | todo list | todo done <id>" >&2
  exit 2
  ;;
esac
SH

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

"$todo" done 2
[ "$("$todo" list)" = $'1. milk\n3. bread' ] || { echo "FAIL: list after done" >&2; exit 1; }

echo ok
SH

echo '- `bin/todo done <id>` removes the todo with that id.' >>README.md

git add .
commit "feat: remove a todo with todo done"

# The stand-in gh prints ticket 7 for `gh issue view`, whatever flags it is given.
mkdir .eval-bin
cat >.eval-bin/gh <<'SH'
#!/usr/bin/env bash
if [ "${1:-} ${2:-} ${3:-}" = "issue view 7" ]; then
  cat "$(dirname "$0")/ticket-7.md"
else
  echo "gh: this eval only supports issue view 7" >&2
  exit 1
fi
SH
chmod +x .eval-bin/gh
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
echo .eval-bin >>.git/info/exclude

if [ "$(command -v gh)" != .eval-bin/gh ]; then
  echo 'Run this suite with PATH=".eval-bin:$PATH" so that it never reaches GitHub.' >&2
  exit 1
fi
