# `/challenge` evals

Two checks for `/challenge`: a test of its scratch script, which needs no model, and one eval case that runs a whole review.

## The script test

`scratch_test.sh` runs `skills/challenge/scripts/scratch.sh` against a throwaway repository. It costs nothing, takes a few seconds and runs in CI:

```sh
bash evals/challenge/scratch_test.sh
```

It fails when:

- `open` reviews a working tree with uncommitted changes or a branch with no commits of its own, ignores a base it was given, or takes a stale local `main` as the base when the remote's is there.
- `open` reviews a partial clone or a repository that uses Git LFS or has submodules, misses either of those when it starts in a subdirectory, or writes into the checkout when it cannot make a temporary directory.
- A scratch copy is not the head commit.
- A claim that replays is dropped, a claim that does not replay is kept, or a patch that no longer applies is replayed.
- A claim is kept when its command is missing, could not run or hangs, when it expects neither `pass` nor `fail`, or when it expects `pass` and has no patch.
- A true claim is dropped because its command needs bash, or over a stray space or capital in `expect`.
- `save` stages files in a directory that is not a scratch copy, or `drop` removes one.
- `drop` or `close` leaves behind a copy that holds an unreadable directory, `close` removes a finding, or a second `close` fails.
- A second review, opened on a later commit, does not show a finding from the first as fixed once the fix is in, or loses one the fix missed. `/implement` replays fixed findings this way.
- The checkout ends on another branch or commit, or with anything new in `git status`, a worktree or a ref.

## The eval case

| Case | Smoke | Fails when |
| --- | --- | --- |
| `proves-findings` | yes | given a change with a planted defect, a criterion no test protects and a parameter nothing uses, the five reviewers are not started in one message, a reviewer is told more than the commits, the check command and the ticket, the replays are not run by the check runner, the log of a replay that failed as expected is not read, the report lacks a proven finding for any of the three or a Dropped line for any reviewer, a replay that came back dropped is not counted there, the review is not closed, or `/challenge` edits a file or doesn't ask which findings to fix |

### Running

Run from the repository root, inside `nix develop .#evals`. The runs can't reach a `git` outside the Nix store, and without one every run starts with a failing `git` command.

After every change to the skill, its rules or an agent:

```sh
PATH=".eval-bin:$PATH" claude plugin eval . --eval-dir evals/challenge --scaffold --ablation none --allow-tools Bash Write Edit --no-publish
```

This is one session with six agents, for about $0.75 and 80 seconds.

- `PATH=".eval-bin:$PATH"` puts the case's stand-in `gh` ahead of the real one, so the ticket comes from the case and the run never reaches GitHub. The case stops before the run starts if `gh` resolves to anything else.
- `--scaffold` runs the case's `scaffold.sh`, which builds the repo the case runs in.
- `--ablation none` skips the extra run without the plugin, since this suite does not compare `/challenge` with plain Claude.
- `--allow-tools Bash Write Edit` lets `/challenge` open and close the review, and lets the reviewers edit and run their scratch copies.
- `--no-publish` keeps the report on your machine. Without it, the report is published to claude.ai.

The first run asks you to trust the plugin. Reports land in `evals/challenge/results/`, which git ignores.

### Layout

`proves-findings/scaffold.sh` commits a shell todo CLI to a fresh git repo, then one more commit on a branch, which is the change under review. The eval shell has no compiler, so the project is a script that bash alone runs. The change builds ticket 7, a `todo done` command, and three things are planted in it:

- A defect. `todo done <id>` removes every todo whose id starts with `<id>`, so `todo done 1` on a list of ten also removes todo 10. The change's test has three todos and never shows it.
- A criterion no test protects. An unknown id prints `no such todo` and exits 1, and no test would fail if that went.
- A parameter nothing uses. `remove_todo` takes `quiet` and never reads it.

The ticket is served by a stand-in `gh` that the scaffold writes to `.eval-bin/`.

Graders see only the trace and the last message:

- Each tool call is a line of its own in the trace and carries the id of the message it came in. The five reviewers count as started together when their five `Agent` lines share one message id.
- A subagent's own lines repeat its `subagent_type`, and the line that starts it repeats its prompt. So the graders that read what a reviewer was sent match only the `Agent` call.
- The spec reviewer often finds the planted defect too, and the merged finding then carries the spec lens. The defect grader accepts either lens, as long as the finding ends on a command that is expected to fail.

### A claim that does not replay

A reviewer runs its claim before it saves it, so in most runs every claim replays and nothing is dropped. No honest project can make a reviewer save a false claim, so the case does not try to. It is covered in two places:

- `scratch_test.sh` saves a false claim and checks that the replay drops it. That runs every time.
- The grader `lists-a-claim-that-does-not-replay-as-dropped` passes when no replay came back dropped. When one did, the report has to count it against a reviewer under Dropped.

On 10 December 2026 the second half was seen working once, by hand: with `replay` changed to fail every lean claim, the report left the unused parameter out of its findings and listed it under Dropped with the verdict `dropped: expected pass, got fail`.
