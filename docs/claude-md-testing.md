# Testing notes for a project's CLAUDE.md

The `tdd` skill holds the rules that are the same everywhere. Each project's CLAUDE.md holds the facts that differ. Paste the section below into the project's CLAUDE.md and fill it in. Keep it to facts: anything that reads as a rule about when to write a test belongs in the skill.

```markdown
## Testing

- **Check command:** `<the one command that must pass before a change is done>`
- **Run one package's tests:** `<command>`
- **Seams:** <the boundaries tests go through, most preferred first>
- **Levels:** <what runs in-process, what needs a real dependency, and how that dependency is started>
- **Fakes:** <what the project fakes, and the package that provides each fake>
- **Golden files:** <where they live and the command that updates them, or "none">
- **Not tested here:** <what this project deliberately leaves untested, and what covers it instead>
```

## Example: a Go command-line tool

```markdown
## Testing

- **Check command:** `nix develop -c make check` (build, golangci-lint, `go test ./...`)
- **Run one package's tests:** `go test ./internal/<pkg>`
- **Seams:** the root command run in-process with arguments and captured output, then exported functions of `internal/*` packages
- **Levels:** everything runs in-process. Tests that need git create a repository in `t.TempDir()`.
- **Fakes:** the clock, through `internal/clock`. Nothing else is faked.
- **Golden files:** `testdata/*.golden`, updated with `go test ./internal/<pkg> -update`
- **Not tested here:** release packaging, which the release workflow covers
```
