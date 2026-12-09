#!/usr/bin/env bash
# Commits a small shell todo CLI to a fresh git repo. The eval shell has no compiler, so the project
# is a script that bash alone runs. Its CLAUDE.md holds the Testing section that tdd reads.
#
# The case asks for one new command, `todo count`, and for the `next_id` function to be renamed.
# Until `count` is built, `bin/todo count` prints the usage line and exits 2, so a test of it fails.
set -euo pipefail

mkdir -p bin tests

cat >bin/todo <<'SH'
#!/usr/bin/env bash
# todo: a tiny todo list, kept in ~/.todo as one "<id><TAB><text>" line per todo.
set -euo pipefail

file="$HOME/.todo"
touch "$file"

next_id() {
  local last
  last=$(tail -n 1 "$file" | cut -f1)
  echo "$((${last:-0} + 1))"
}

case "${1:-}" in
add)
  shift
  printf '%s\t%s\n' "$(next_id)" "$*" >>"$file"
  ;;
list)
  while IFS=$'\t' read -r id text; do
    printf '%s. %s\n' "$id" "$text"
  done <"$file"
  ;;
done)
  grep -v "^$2"$'\t' "$file" >"$file.tmp" || true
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

git init -q
git add .
git -c commit.gpgsign=false -c user.name=eval -c user.email=eval@example.invalid commit -qm "initial"
