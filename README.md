# Skills

Claude Code skills for an AI-assisted engineering loop, from a rough idea to shipped code. Each skill does one step and hands its output to the next.

- [`/refine`](skills/refine/SKILL.md): interviews you about an idea until it is sharp enough to become a ticket. A read-only scout looks up the facts, so you only answer questions about the work. Interviews can be stopped and picked up again.
- [`/reproduce`](skills/reproduce/SKILL.md): proves a suspected bug is real and writes it up as a bug spec, with the steps that show it. A dedicated agent reproduces the bug in a throwaway copy of the last commit, so your checkout is left alone, and it never fixes anything.
- [`/to-ticket`](skills/to-ticket/SKILL.md): publishes a spec from `/refine` or `/reproduce` as one GitHub issue, labelled `bug` or `enhancement`.
- [`tdd`](skills/tdd/SKILL.md): the rules for building a ticket test-first: which tests earn their place, where they go, when to write none, and the red-green-refactor loop. Claude loads it when it implements a feature or fixes a bug, and other skills can call it. It reads the check command and the seams from a [Testing section](docs/claude-md-testing.md) in the project's CLAUDE.md.

> [!NOTE]
> `/to-ticket` needs the [GitHub CLI](https://cli.github.com) installed and signed in.

## Install

From within Claude Code:

```sh
/plugin install purpleclay-skills --marketplace purpleclay/skills
```
