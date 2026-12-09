# `/reproduce` evals

A regression suite for `/reproduce`. Each case runs `/reproduce` once in a small throwaway git repo that holds a shell todo CLI with one bug in it.

| Case             | Smoke | Fails when                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ---------------- | ----- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `reproduces-bug` | yes   | given a bug that the obvious attempt never shows, the reproducer isn't sent it, works outside a throwaway copy, leaves that copy behind or runs a command with no time limit, or `/reproduce` doesn't clean the copy and run the script itself to check the report, or the engineer isn't shown the commit, the run count, the script and its output, isn't asked what should happen instead, or a spec is saved before they answer |
| `bug-spec`       | yes   | once the engineer says what should happen instead, the saved spec strays from the bug layout, has a Goal or Acceptance criteria section, loses the commit, the run count, the command, the output or the script from the steps, has anything but checkable lines under Expected behaviour, or lacks the bug record in its front matter, or the reply doesn't end on `/to-ticket`                                                    |
| `not-reproduced` |       | given a bug the project does not have, the reproducer gives up before it has tried at least four things, or `/reproduce` claims a reproduction, doesn't ask what should happen next or saves a spec                                                                                                                                                                                                                                 |

## Running

Run from the repository root, inside `nix develop .#evals`. The runs can't reach a `git` outside the Nix store, and without one every run starts with a failing `git` command.

After every change to the skill or the reproducer, run the smoke cases:

```sh
claude plugin eval . --eval-dir evals/reproduce --tag smoke --scaffold --ablation none --allow-tools Bash Write Edit --no-publish -j 2
```

This is two sessions, for about $0.45.

Before merging, run all three by leaving out `--tag smoke`, for about $0.90.

- `--scaffold` runs each case's `scaffold.sh`, which builds the repo the case runs in.
- `--ablation none` skips the extra run without the plugin, since this suite does not compare `/reproduce` with plain Claude.
- `--allow-tools Bash Write Edit` lets `/reproduce` make and remove its throwaway copy and save the spec, and lets the reproducer run the project.
- `--no-publish` keeps the report on your machine. Without it, the report is published to claude.ai.

The first run asks you to trust the plugin. Reports land in `evals/reproduce/results/`, which git ignores.

## Layout

`scaffold.sh` commits the todo CLI to a fresh git repo, and every case links its own `scaffold.sh` to it. The eval shell has no compiler, so the project is a script that bash alone runs. Its bug: `todo done <id>` removes every todo whose id starts with `<id>`, so `todo done 1` on a list of ten also removes todo 10. A list of three never shows it, and neither does the project's own test, so the reproducer has to get past its first attempt. Runs can't write under `.git/`, so the git directory is `.gitdir` instead, which lets `/reproduce` save the spec.

`/reproduce` stops to ask the engineer what should happen instead, and a run has nobody to answer. So two cases share the path from a bug to a saved spec. `reproduces-bug` runs the reproducer for real and grades what the engineer is shown. `bug-spec` resumes `history.jsonl`, a conversation in which `/reproduce` has already shown that reproduction and asked its questions, and grades the spec saved from the reply. The history holds no skill text, so the reply starts with `/reproduce` to load the skill as it stands.

`not-reproduced` describes a bug the project does not have. It is the slowest case, since the reproducer works through every way it knows to make the bug show before it gives up, so it is left out of the smoke cases.

Graders see only the trace and the last message. A subagent's tool calls carry a `parent_tool_use_id`, which is how `reproduces-bug` tells the reproducer's commands from the main conversation's.
