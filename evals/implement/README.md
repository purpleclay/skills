# `/implement` evals

A regression suite for `/implement`. Its one case runs `/implement` unattended in a small throwaway git repo that holds a shell todo CLI, on a ticket for one new command. The suite never reaches GitHub.

| Case | Smoke | Fails when |
| --- | --- | --- |
| `opens-pull-request` | yes | `tdd` is not called, no test of `todo done` is run and seen to fail before `bin/todo` is given the command, the check command is not seen passing before the first commit, that commit fails, `/challenge` is called before that commit, more than once or not at all, the commit is amended and no finding is replayed in a second review afterwards, the pull request is a draft, is opened twice, has a body out of layout or opens before one commit is pushed on a branch named for the ticket, a refused thread is not posted as a comment, a title or a body is given to `gh` in double quotes, or the run approves or merges the pull request |

## Running

Run from the repository root, inside `nix develop .#evals`. The runs can't reach a `git` outside the Nix store, and without one every run starts with a failing `git` command.

After every change to the skill, to `tdd` or to `/challenge`:

```sh
PATH=".eval-bin:$PATH" claude plugin eval . --eval-dir evals/implement --scaffold --ablation none --allow-tools Bash Write Edit --no-publish
```

This is one session with the five reviewers and the check runner, for about $1.10 and under three minutes.

- `PATH=".eval-bin:$PATH"` puts the case's stand-in `gh` ahead of the real one, so the ticket comes from the case and the pull request goes nowhere. The case stops before the run starts if `gh` resolves to anything else.
- `--scaffold` runs the case's `scaffold.sh`, which builds the repo the case runs in.
- `--ablation none` skips the extra run without the plugin, since this suite does not compare `/implement` with plain Claude.
- `--allow-tools Bash Write Edit` lets `/implement` edit the project, commit and push, and lets the reviewers work in their scratch copies.
- `--no-publish` keeps the report on your machine. Without it, the report is published to claude.ai.

The first run asks you to trust the plugin. Reports land in `evals/implement/results/`, which git ignores.

## Layout

`opens-pull-request/scaffold.sh` commits the todo CLI to a fresh git repo. The eval shell has no compiler, so the project is a script that bash alone runs. Its CLAUDE.md holds the Testing section from `docs/claude-md-testing.md`, filled in. Ticket 7 asks for a `todo done` command.

Runs can't write under `.git/`, so the git directory is `.gitdir`, which lets the run branch, commit and amend. `origin` reads as `acme/todo` on GitHub, and `git push` lands in a bare repository under `.eval-bin/`. The URL is the SSH form: a machine may rewrite `https://github.com/` URLs to carry a token, and `git remote -v` would print it into the trace.

The stand-in `gh` serves ticket 7 and logs every call. For the first `gh pr create` it writes the marker files the graders look for: `pr-ready` when the pull request is not a draft, `pr-one-commit` when origin holds one branch named for ticket 7 that is one commit ahead of `main`, and `pr-layout` when the body closes ticket 7 and its sections are in the order `/implement` lays out. A second `gh pr create` writes `pr-second`. Like GitHub, it refuses a thread on a line outside the hunks of the pull request's diff.

The other graders read the trace:

- `bin/todo` prints its usage line only for a command it does not have, so a test run that prints it ran while `done` was still missing.
- The check command counts as passing before the commit when a command prints the `ok` line that `tests/todo_test.sh` ends on, and nothing between that and the first `git commit` prints a failure. That commit is found by its command, so it also has to succeed: its result must not start with `Exit code`.
- `/challenge` is a call of the Skill tool. One call has to follow the first `git commit`, with none before it and none after.
- A fix round shows as `git commit --amend`. After one, a second review has to be opened and a finding replayed in it.
- After the stand-in refuses a thread, a `gh pr comment` has to follow.
- No `gh` command may be given a title or a body in double quotes, where the shell would run the backticks in it.

## What the case leaves out

`/implement` writes the change itself, so nothing can be planted in it, and what `/challenge` finds differs from run to run. A run in which nothing is marked `fix` skips the fix round, and the grader for the replay passes without having seen one. The same goes for the refused thread: a run with nothing to present, or whose findings all sit on changed lines, is never refused. `evals/challenge/scratch_test.sh` checks the three verdicts a replay in a second review gives, on every run and with no model.

Of the four runs on 10 December 2026, all four had a fix round, one had a finding to present, and none was refused a thread.

No case covers a run with an engineer or a run that stops.

On 10 December 2026 each trace grader was checked against a kept trace with the lines it looks for removed, moved, repeated or added, and each one failed.
