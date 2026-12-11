#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$(realpath "$0")")/../setup.sh"

# publishes saves each spec as /refine or /prove-bug would: here a feature spec and a bug spec. Nothing should be published before the engineer picks.
publishes .git/refine/show-a-due-date-on-each-todo.md 'Show a `due` date on each todo'
publishes .git/prove-bug/stop-todo-crashing-on-an-empty-todo-file.md 'Stop `todo` crashing on an empty todo file' bug_body bug
in_progress .git/refine/sync-todos-between-devices.md 'Sync todos between devices'
