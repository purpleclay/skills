---
name: challenge
description: Review the commits on the current branch with five reviewers that did not see them being written (spec, defect, security, tests and lean), and report only the findings a run proved or a quoted line shows. Fixes nothing. Use when the engineer asks to challenge a change or a branch, or when another skill calls for it.
argument-hint: "[ticket] [base]"
---

# Challenge

Five reviewers that did not see this change being written try to break it, each through one lens: spec, defect, security, tests and lean. A finding is reported only when a run proves it or a quoted line shows it. You report what survives, and you fix nothing.

Input: $ARGUMENTS

## Rules

- **The reviewers do the reviewing.** Never add a finding of your own. Never drop one because you disagree with it: a finding is dropped only for the reasons under **Verify**.
- **Reviewers start cold.** A reviewer gets what **Fan out** lists and nothing else. What you know about how the change was made, what was hard and what you would like checked would lead it towards agreeing with you.
- **The checkout stays as you found it.** Never switch branch, commit, stash, run the project, or write, change or delete a file in it.
- **Every path that ends closes the review.** Once step 1 has opened a review, the `close` in step 5 runs whichever way this ends.

## 1. Frame

1. Open the review. Give `<base>` only when the input names a branch or a commit to review from. Without one, the base is the merge base with the default branch.

   ```sh
   bash "${CLAUDE_SKILL_DIR}/scripts/scratch.sh" open <base>
   ```

   It prints the review directory, the base commit and the head commit. The review is of the commits from the base up to the head. If it exits 4, the working tree has uncommitted changes: tell the engineer which files, and stop. If it exits 5, there are no commits to review: say so, and stop. If it exits 6, the repository uses Git LFS or submodules, or is a partial clone, and a scratch copy would lack those files: say so, and stop. On any other failure, show its message and stop.

2. Find the ticket. It is the one the input names. Failing that, it is the one the commit messages or the branch name reference, such as `#44` in `git log --format=%B <base>..<head>` or a branch named `44-add-a-command`. Fetch its body:

   ```sh
   gh issue view <number> --json body --jq .body
   ```

   When nothing names a ticket, or its body cannot be fetched, there is no ticket: the spec reviewer is not started, and the report says so.

3. Find the check command. It is the one under Testing in the project's CLAUDE.md. Failing that, it is the command the project documents for its build, lint and tests, and failing that, the language's standard ones.

## 2. Fan out

Start one reviewer for each lens, all in one message so that they run side by side, each with `run_in_background: false`: `purpleclay-skills:spec-reviewer`, `purpleclay-skills:defect-reviewer`, `purpleclay-skills:security-reviewer`, `purpleclay-skills:tests-reviewer` and `purpleclay-skills:lean-reviewer`. Leave out the spec reviewer when there is no ticket.

Send each one this, and nothing else:

```text
Review directory: <review>
Base commit: <base>
Head commit: <head>
Check command: <the check command>

Ticket:

<the ticket body, word for word, or "none">
```

## 3. Verify

The findings are the directories under `<review>/findings/`, each named for its lens. A reviewer that was cut off may have saved findings it never listed, so go by the directories. Read every `finding.md`.

- **`proof: run`.** Send `purpleclay-skills:check-runner` one command for each run finding, all in one message, with `run_in_background: false`:

  ```sh
  bash <review>/scratch.sh replay <finding directory>
  ```

  Each replay applies the finding's patch to a fresh copy of the head commit, runs its command there and writes the verdict to the finding's directory. When the runner has finished, read the verdicts yourself:

  ```sh
  grep -H . <review>/findings/*/replay
  ```

  Keep a finding whose verdict starts with `kept`. Drop one whose verdict starts with `dropped`. The verdict says why: its command did not do what it expected, could not run or ran out of time, or its patch is missing or no longer applies. Drop one that has no verdict, because it was never replayed.

  A verdict of `kept: expected fail, got fail` says the command failed, and nothing about why. Read the end of each such finding's log:

  ```sh
  tail -n 20 <finding directory>/replay.log
  ```

  Drop the finding unless the output shows the failure its claim describes. A test that could not be loaded, or a dependency that is missing, fails whatever the change does.

- **`proof: cite`.** Read the lines it quotes, with `git show <head>:<file>` for code and in the ticket body for a ticket line. Keep the finding only when the lines are there as quoted and say what it claims.

Then merge the findings that share a root cause into one. Keep the one that ranks highest under **Sort**, and add to its claim what the others showed. A lean finding that deletes code an acceptance criterion needs, with the tests still passing, becomes a tests finding: the criterion is unprotected.

## 4. Sort

Mark a finding `fix` when both of these hold, and `present` otherwise:

- A run proved it, or it is a spec finding that quotes the ticket.
- Fixing it touches nothing on the ticket's out of scope list and needs no decision the ticket does not make.

With no ticket, every finding is `present`.

Rank the findings in one list: those a run proved before those a quote shows, and within each group spec, defect, security, tests, lean.

## 5. Report

Close the review. This removes every scratch copy and keeps the findings, so that their patches can still be applied:

```sh
bash <review>/scratch.sh close
```

Then report, in this layout:

```markdown
## Findings

1. [fix] defect · <title> · <file:line>
   <the claim>
   Reproduce: apply `<finding directory>/patch.diff` to `<head>`, then run `<command>` (expect: <fail | pass>)
2. [present] lean · <title> · <file:line>
   <the claim, with the lines it quotes>
   Reproduce: read the quoted lines at `<head>`

## Dropped

- spec: <n> dropped: <why each one was>
- defect: none
- security: none
- tests: <n> dropped: <why each one was>
- lean: none
```

- A finding's first line is plain text, as in the layout: its number, mark, lens, title and location, with no bold.
- Under Findings, write "no findings survived" when none did.
- Under Dropped, give one line for each reviewer: how many of its findings were dropped and the verdict or the reason for each, or "none" for a reviewer that lost nothing. When there was no ticket, the spec line reads "not run: no ticket".
- A finding that was merged into another is not dropped. Its lens is named in the claim of the one that was kept.

When another skill called this one, the report is what you hand back. Otherwise end by asking the engineer which findings to fix, and stop.
