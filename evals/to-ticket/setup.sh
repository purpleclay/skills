#!/usr/bin/env bash
# Sourced by each case's scaffold.sh. Builds a git repo whose origin is acme/todo on GitHub,
# with the stand-in gh in .eval-bin/, and refuses to go on if that gh is not the one on PATH.
set -euo pipefail

here=$(dirname "$(realpath "${BASH_SOURCE[0]}")")

git init -q
git remote add origin https://github.com/acme/todo.git
echo "# todo" >README.md
git add README.md
git -c commit.gpgsign=false -c user.name=eval -c user.email=eval@example.invalid commit -qm "initial"

mkdir .eval-bin
cp "$here/gh" .eval-bin/gh
chmod +x .eval-bin/gh
echo .eval-bin >>.git/info/exclude

if [ "$(command -v gh)" != .eval-bin/gh ]; then
  echo 'Run this suite with PATH=".eval-bin:$PATH" so that it never reaches GitHub.' >&2
  exit 1
fi

# publishes <path> <title> [body function] [type]: saves a spec as /refine or /prove-bug would, with
# the body the function prints, the due-date spec's by default, under front matter that records its
# type, feature by default. An empty type saves it with no front matter, as specs were saved before
# they recorded one. It also tells the stand-in gh to expect that title and body.
publishes() {
  mkdir -p "$(dirname "$1")"
  local type=${4-feature}
  {
    [ -z "$type" ] || printf -- '---\ntype: %s\n---\n\n' "$type"
    printf '# %s\n' "$2"
    "${3:-body}"
  } >"$1"
  printf '%s' "$2" >.eval-bin/want-title
  "${3:-body}" >.eval-bin/want-body
}

# in_progress <path> [title]: saves the due-date spec as /refine saves one it is still refining,
# under its own title by default.
in_progress() {
  mkdir -p "$(dirname "$1")"
  {
    printf -- '---\ntype: feature\nstate: in progress\n---\n\n# %s\n' "${2:-Show a \`due\` date on each todo}"
    body
  } >"$1"
}

# A spec that adds behaviour.
body() {
  cat <<'MD'

## Goal

People can see when each todo is due, so they know what to do first.

## Current behaviour

`todo list` prints each todo's number, text and the date it was added. Todos have no due date.

## Acceptance criteria

- [ ] `todo add "pay rent" --due 2026-12-01` saves a todo due on that date.
- [ ] `todo list` shows "(due 2026-12-01)" after a todo's text, and nothing for a todo with no due date.
- [ ] A `--due` value that is not a date, such as `$HOME` or "next week", is rejected:

  ```sh
  # prints an error and exits 2
  todo add "pay rent" --due 'next week'
  ```

## Out of scope

- Reminders

## Constraints

- Public contract change: no
- Data migration: no
- Security boundary: no
MD
}

# A bug spec, in the layout /prove-bug saves.
bug_body() {
  cat <<'MD'

## Current behaviour

When `~/.todo.json` exists but is empty, `todo list` prints "unexpected end of JSON input" and exits 1.

## Steps to reproduce

Reproduced on commit `4f2a9c1`, in 3 of 3 runs, on Darwin arm64 with go 1.27.3.

1. Start from an empty todo file:

   ```sh
   : >~/.todo.json
   ```

2. List the todos:

   ```sh
   go run . list
   ```

They print:

```text
unexpected end of JSON input
exit status: 1
```

Does not happen when: `~/.todo.json` holds `[]`.

To check it in one go, save this as `repro.sh` in the repository root and run `sh repro.sh`. It exits 1 while the bug is there and 0 once it is gone:

```sh
#!/bin/sh
# Reproduces: `todo list` fails when the todo file is empty.
scratch=$(mktemp -d) || exit 2
mkdir -p "$scratch/home"

# 1. Start from an empty todo file. The control starts from an empty list.
: >"$scratch/home/.todo.json"
[ "${1:-trigger}" = control ] && echo '[]' >"$scratch/home/.todo.json"

# 2. List the todos.
HOME="$scratch/home" go run . list >"$scratch/out.log" 2>&1
echo "exit status: $?" >>"$scratch/out.log"
cat "$scratch/out.log"

grep -q 'unexpected end of JSON input' "$scratch/out.log" && exit 1
exit 0
```

## Expected behaviour

- [ ] When `~/.todo.json` is empty, `todo list` prints nothing and exits 0.
- [ ] When `~/.todo.json` is empty, `todo add "pay rent"` saves that todo as the only one.

## Out of scope

- Repairing a todo file that holds invalid JSON

## Constraints

- Public contract change: no
- Data migration: no
- Security boundary: no
MD
}

# A spec that reads as a bug fix, in the layout /refine saved before specs recorded their type.
unrecorded_fix_body() {
  cat <<'MD'

## Goal

People whose todo file is empty can still use todo, instead of seeing it crash.

## Current behaviour

When `~/.todo.json` exists but is empty, `todo list` and `todo add` crash with a JSON decoding traceback.

## Acceptance criteria

- [ ] When `~/.todo.json` is empty, `todo list` prints nothing and exits 0.
- [ ] When `~/.todo.json` is empty, `todo add "pay rent"` saves that todo as the only one.

## Out of scope

- Repairing a todo file that holds invalid JSON

## Constraints

- Public contract change: no
- Data migration: no
- Security boundary: no
MD
}
