#!/usr/bin/env bash
# Commits a small shell todo CLI to a fresh git repo, the starting point for each case. The eval
# shell has no compiler, so the project is a script that bash alone runs.
#
# It holds one bug: `todo done <id>` removes every todo whose id starts with <id>, so `todo done 1`
# on a list of ten also removes todo 10. Three todos never show it, and neither does its own test.
#
# Runs can't write under .git/, so the git directory is .gitdir instead, which lets /reproduce save the
# spec as it would for real.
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
done)
  grep -v "^$2" "$file" >"$file.tmp" || true
  mv "$file.tmp" "$file"
  ;;
*)
  echo "usage: todo add <text> | todo list | todo done <id>" >&2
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

"$todo" done 2
[ "$("$todo" list)" = $'1. milk\n3. bread' ] || { echo "FAIL: list after done" >&2; exit 1; }

echo ok
SH
chmod +x tests/todo_test.sh

cat >README.md <<'MD'
# todo

A tiny command-line todo list.

- `bin/todo add <text>` adds a todo.
- `bin/todo list` prints each todo with its id.
- `bin/todo done <id>` removes the todo with that id.

Run the tests with `tests/todo_test.sh`.
MD

git init -q --separate-git-dir=.gitdir
echo "gitdir: .gitdir" >.git
echo /.gitdir >>.gitdir/info/exclude
git add .
git -c commit.gpgsign=false -c user.name=eval -c user.email=eval@example.invalid commit -qm "initial"
