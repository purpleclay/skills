---
name: prove-bug
description: Prove a suspected bug is real and write it up as a bug spec that /to-ticket publishes. Never fixes the bug. Interactive only.
argument-hint: "[what goes wrong]"
disable-model-invocation: true
---

# Prove bug

Prove a suspected bug is real, then write it up as a bug spec that `/to-ticket` publishes. You never fix the bug or say how to: whoever picks up the ticket does that, starting from a test written before the fix.

Input: $ARGUMENTS

This skill needs a human. If the first word of the input is `--auto`, say so and stop. Anywhere else, `--auto` is part of the description. If there is no input, ask what goes wrong, and carry on from the answer.

If the description gives nothing to run and nothing to look for, with no command, no input and no error text or wrong output, ask once what they ran and what they saw. Then go on with whatever they answer.

## Rules

- **The reproducer does the reproducing.** Never run the project's code, read its files or search it yourself. There are two exceptions, both in the throwaway copy: you run the reproducer's script to check its report, and you read the script and the reproducer's notes. You have not seen the code, so never say what a fix would touch.
- **The checkout stays as you found it.** Never switch branch, commit, stash, or write, change or delete a file in it. The only files you write are the throwaway copy below and the spec.
- **Their words first.** What should happen instead, what is out of scope and what a fix must keep to are the engineer's to say. Ask, and never propose the answer. If their description of the bug already says what should happen, read that back as checkable lines for them to correct.
- **Every path that ends removes the copy.** Whichever way this ends, the last thing you run is the removal in step 5.
- **End on the next step.** When you stop with a spec saved, close with one line that names the spec by its title and `/to-ticket`, then stop. Never show the spec's path, or the path of the throwaway copy.

## Reproduce it

1. Run `git status --porcelain`. The copy will hold the last commit alone. If any line starts with something other than `??`, a tracked file has changes the copy will not have: tell the engineer, and ask whether to go on or to stop so they can commit first. If every line starts with `??`, tell them in one line that their untracked files are left out, and go on.

2. Make a throwaway copy of the current commit, outside the checkout:

   ```sh
   dir=$(mktemp -d) && hash=$(git rev-parse HEAD) \
     && git clone --quiet --no-checkout --no-hardlinks "$(git rev-parse --path-format=absolute --git-common-dir)" "$dir/checkout" \
     && git -C "$dir/checkout" remote remove origin \
     && git -C "$dir/checkout" checkout --quiet --detach "$hash" \
     && mkdir "$dir/tmp" "$dir/cache" \
     && echo "directory: $dir" \
     && echo "commit: $hash" \
     && echo "subdirectory: $(git rev-parse --show-prefix)" \
     && echo "system: $(uname -sm)" \
     && echo "uncommitted changes left out: $([ -n "$(git status --porcelain)" ] && echo yes || echo no)" \
     && echo "ignored files left out:" && git status --porcelain --ignored | sed -n 's/^!! /  /p' | head -20
   ```

   The copy is a clone with no remote, never a worktree, so nothing the reproducer does with git can reach this repository. `--no-hardlinks` gives it its own object files, so removing it cannot touch this repository's either.

3. Send the `purpleclay-skills:reproducer` agent the engineer's description, word for word, then the lines that command printed, as they are, with `run_in_background: false`. Send nothing else: no guess at the cause, and no suggestion of where to look.

4. When it reports **Reproduced**, check the report before you believe it. The script limits its own steps. Set the Bash tool's `timeout` to twice the report's longest run, and to no less than 120000 milliseconds, so that the run is not moved to the background first.

   ```sh
   cd "<dir>/checkout" && git clean -fdxq && git rev-parse HEAD && git status --porcelain
   cd "<dir>/checkout" && TMPDIR="<dir>/tmp" REPRO_CACHE="<dir>/cache" sh "<dir>/repro.sh"; echo "exit=$?"
   cd "<dir>/checkout" && TMPDIR="<dir>/tmp" REPRO_CACHE="<dir>/cache" sh "<dir>/repro.sh" control; echo "exit=$?"
   ```

   The report holds when all of these are true:

   - The hash is the commit from step 2, and the status prints nothing. The clean removes every file the reproducer left in the copy, so the script has only the commit to work from. A line that is still there means a tracked file was changed.
   - The script exits 1. If the report's runs say it shows only some of the time, run it up to as many times as the report did and stop at the first exit of 1.
   - The control exits 0.

   If a check fails, tell the engineer which one in a line, and carry on as **It did not reproduce**, with the report as the closest it came. If all hold, read `<dir>/repro.sh` and keep its contents and the output of your own run. The spec uses those, never the report's copies.

5. Remove the copy. After **Reproduced**, do it now. After **Blocked** or **Not reproduced**, keep the copy until the engineer has answered, so that another attempt starts where this one stopped, then remove it.

   ```sh
   [ -d "<dir>/checkout/.git" ] && chmod -R u+w "<dir>" && rm -rf "<dir>"
   ```

   The test stops a wrong path being removed, and the `chmod` is there because some caches are written read-only.

If the reproducer stopped before it reported, read `<dir>/notes.md` and carry on as **It did not reproduce**, with what the notes hold.

## It reproduced

Show the engineer the commit, the environment, how many runs showed the bug, the script, and the output of your own run. If the report's Also seen is not "nothing", say in one line that this is a separate bug for a separate `/prove-bug`. Then ask these three questions in one message, laid out as in **Questions** below:

1. **Expected behaviour**: what should happen instead.
2. **Out of scope**: name up to three adjacent things, taken only from what the reproduction shows, and ask for each whether a fix covers it. They are the other commands, flags, inputs and files that appear in the script or its output, and the cases under the report's Control and Also does not show. If the reproduction shows nothing adjacent, ask openly what a fix must leave alone.
3. **Constraints**: ask whether a fix may change a public contract, migrate data or cross a security boundary, and whether anything else must hold however the code looks. Propose no answers. "Don't know" is an answer, and goes in the spec as unknown.

From their reply, write each thing that should happen as one checkable line under Expected behaviour, such as "an environment variable the CLI does not use is ignored, whatever its value". "It should work" cannot be checked: if no answer gives a behaviour a test or a command could check, ask question 1 again, on its own, before you write the spec.

Then save the spec and show it without its front matter, in one block fenced with four backticks, because the spec has three-backtick blocks inside it. End on `/to-ticket`, as in **End on the next step**. If the engineer replies with a correction, save it again and end the same way.

## It was blocked

Write no spec. Show the engineer at most six lines: the commit, what blocked the reproducer, the evidence and what would unblock it. Say plainly that this is no sign either way about the bug. Then ask what should happen next, and do what they say, as under **It did not reproduce**.

## It did not reproduce

Write no spec yet. Show the engineer a summary of at most eight lines: the commit, what the reproducer tried, the closest it came and what it says would help. Then ask what should happen next, as an open question, and do what they say:

- **They give more detail.** Send the same reproducer the new detail, if your tools can message an agent that has finished. Otherwise start a new one with their first description, the new detail and the lines from step 2, and tell it to read `<dir>/notes.md` first. Then go on from step 4.
- **They want it written up anyway.** Ask the three questions, then save the spec. Its Steps to reproduce opens with "Not reproduced on commit `<hash>`." and gives the steps as the engineer describes them, with no script and no output nobody saw.
- **They drop it.** Stop, and save nothing.

## Questions

Lay out every question like this, with a blank line between its parts: its number and a label in bold, then the question, then one line in italics on what the answer decides. Between neighbouring questions, put a line of 80 `─` characters, with a blank line either side.

```markdown
**1 · Expected behaviour**

What should `todo list` do instead when the todo file is empty?

*Decides: the lines a fix is checked against.*
```

## Spec

Save the spec as `<git-dir>/prove-bug/<slug>.md`, making the directory if it is missing. `git rev-parse --path-format=absolute --git-common-dir` gives `<git-dir>`. `<slug>` is the title in lower case, with each run of anything but letters and digits turned into one hyphen and none at either end, adding `-2`, `-3` and so on if another spec has it. `/to-ticket` finds it there.

Fill in this template in the engineer's vocabulary, in plain sentences. It has these sections in this order, and no Goal or Acceptance criteria: Expected behaviour is what a fix is checked against.

`````markdown
---
type: bug
---

# <An outcome in the imperative, such as "Stop `todo list` failing on an empty todo file">

## Current behaviour

<What happens today, as behaviour, in at most three sentences.>

## Steps to reproduce

Reproduced on commit `<hash>`, in <shown> of <run> runs, on <environment>.

1. <What the step does, from the script's comment>:

   ```sh
   <the step's command, as a person would type it>
   ```

They print:

```text
<the output seen>
```

Does not happen when: <the control, then each case the report says does not show it>

To check it in one go, save this as `repro.sh` in the repository root and run `sh repro.sh`. It exits 1 while the bug is there and 0 once it is gone:

```sh
<the script>
```

## Expected behaviour

- [ ] <One observable behaviour per line, checkable by a test or a command>

## Out of scope

- <One adjacent thing per line that a fix must not do, or "Nothing adjacent">

## Constraints

- <One line per thing the engineer said must hold however the code looks>
- Public contract change: yes / no / unknown
- Data migration: yes / no / unknown
- Security boundary: yes / no / unknown
`````

- **Only the reproduction that worked.** Steps to reproduce holds the script as you read it from the copy and the output of your own run, both unchanged, and nothing about the attempts that failed.
- **The numbered steps come from the script.** Each is one numbered step of the script, written as the command a person would type: no `build`, `run` or `limit` in front, and `~` or a plain file name where the script uses its scratch directory. Add no step the script does not have.
- **Nothing made up.** A Constraints line exists only when the engineer said it. Leave the first line out when they named nothing.
- **Nothing from the throwaway copy.** No line names its directory.
