# Skills

Claude Code skills for an AI-assisted engineering loop, from a rough idea to shipped code. Each skill does one step and hands its output to the next.

- [`/refine`](skills/refine/SKILL.md): interviews you about an idea until it is sharp enough to become a ticket. A read-only scout looks up the facts, so you only answer questions about the work. Interviews can be stopped and picked up again.
- [`/prove-bug`](skills/prove-bug/SKILL.md): proves a suspected bug is real and writes it up as a bug spec, with the steps that show it. A dedicated agent reproduces the bug in a throwaway copy of the last commit, so your checkout is left alone, and it never fixes anything.
- [`/to-ticket`](skills/to-ticket/SKILL.md): publishes a spec from `/refine` or `/prove-bug` as one GitHub issue, labelled `bug` or `enhancement`.
- [`tdd`](skills/tdd/SKILL.md): the rules for building a ticket test-first: which tests earn their place, where they go, when to write none, and the red-green-refactor loop. Claude loads it when it implements a feature or fixes a bug, and other skills can call it. It reads the check command and the seams from a [Testing section](docs/claude-md-testing.md) in the project's CLAUDE.md.
- [`/challenge`](skills/challenge/SKILL.md): reviews the commits on your branch before a pull request opens. Five reviewers that did not see the change being written each try to break it through one lens: spec, defect, security, tests and lean. A finding is reported only when a run proves it or a quoted line shows it, and every run is replayed on a clean copy of the head commit first. It fixes nothing and leaves your checkout alone.
- [`/implement`](skills/implement/SKILL.md): takes one ticket to an open pull request for a human to review. It builds the change test-first through `tdd`, has `/challenge` review the commit, fixes once each proven finding the ticket covers, and posts up to five of the others as threads on the pull request. The body gives the test or command that shows each acceptance criterion. Add `unattended` after the ticket and it asks nobody anything: it makes the choices a revert would undo and records them in the pull request. At any other choice it labels the ticket blocked, comments with the question a human must answer and stops.

> [!NOTE]
> `/to-ticket` needs the [GitHub CLI](https://cli.github.com) installed and signed in. `/implement` needs it too. `/challenge` reads the ticket with it, and skips the spec review when it cannot. `/challenge` cannot review a repository that uses Git LFS or submodules, or a partial clone.

## Install

From within Claude Code:

```sh
/plugin install purpleclay-skills --marketplace purpleclay/skills
```
