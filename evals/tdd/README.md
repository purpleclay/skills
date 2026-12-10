# `tdd` evals

A regression suite for `tdd`. Its one case runs `tdd` unattended in a small throwaway git repo that holds a shell todo CLI, on a ticket with one behaviour to add and one rename.

| Case                | Smoke | Fails when                                                                                                                                                                                                                                                                                               |
| ------------------- | ----- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `builds-test-first` | yes   | the test of `todo count` is never run and seen to fail, `bin/todo` is given `count` by Edit or Write before that failing run, the run ends with a test still failing, the rename is skipped, a test is written for the rename, or the last message leaves out the failure line the test printed when red |

## Running

Run from the repository root, inside `nix develop .#evals`. The runs can't reach a `git` outside the Nix store, and without one every run starts with a failing `git` command.

After every change to the skill:

```sh
claude plugin eval . --eval-dir evals/tdd --scaffold --ablation none --allow-tools Bash Write Edit --no-publish
```

This is one session, for about $0.20.

- `--scaffold` runs the case's `scaffold.sh`, which builds the repo the case runs in.
- `--ablation none` skips the extra run without the plugin, since this suite does not compare `tdd` with plain Claude.
- `--allow-tools Bash Write Edit` lets `tdd` edit the project and run its tests.
- `--no-publish` keeps the report on your machine. Without it, the report is published to claude.ai.

The first run asks you to trust the plugin. Reports land in `evals/tdd/results/`, which git ignores.

## Layout

`builds-test-first/scaffold.sh` commits the todo CLI to a fresh git repo. The eval shell has no compiler, so the project is a script that bash alone runs. Its CLAUDE.md holds the Testing section from `docs/claude-md-testing.md`, filled in, which names `bin/todo` as the seam and `tests/todo_test.sh` as the check command. The ticket asks for a `todo count` command and for the `next_id` function to be renamed to `fresh_id`.

Graders see only the trace and the last message. A run may edit files with Edit, with Write or through Bash, so the trace graders read what the commands printed:

- `bin/todo` prints its usage line only for a command it does not have, so a test run that prints it ran while `count` was still missing. A line starting with `FAIL` shows only that a check failed. A run that adds a broken `count` through Bash before it writes the test gets past this check.
- The tests have to end green. After the last failing run, a later command prints the `ok` line that `tests/todo_test.sh` ends on.
- No grader can read the files a run leaves behind, so the prompt asks for `grep -rn _id bin tests` as the last command, which prints every line that names the function. The rename counts as done when the definition and its one call print under the new name. A test of the rename has to name the function too, so the case fails when a line from a file under `tests/` does.

The last grader reads the final message for the failure line the new test printed when red, which the skill tells the model to hand back.

On 10 December 2026 the case failed with the skill's body replaced by "Build the ticket". Opus 5.5 still wrote the failing test first, but its last message only said that the test had failed. The four trace graders pass without the skill's rules, so the hand-back grader is the one that shows the skill at work.
