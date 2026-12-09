---
name: tdd
description: Rules for building behaviour test-first. Covers which tests earn their place, where they go, when not to write one, and the red-green-refactor loop. Use when implementing a feature or fixing a bug.
---

# TDD

Build behaviour through the red-green-refactor loop. The aim is working behaviour protected by the fewest tests that would catch its loss. Coverage is not an aim.

Read the project's testing notes in CLAUDE.md first. They say where the seams are, what level tests run at and how to run them. Where they are silent, follow the tests that already sit next to the code. When the project has no tests at all, use the language's built-in test tool, such as `go test` or `cargo test`. If the language has none, verify with a command and keep its output. Never add a test framework, mocking library or test helper package the project does not already use.

You are unattended when whoever called you says so. Otherwise an engineer is with you. Committing, pushing and opening the pull request belong to the caller: you hand back what the pull request needs, listed under **What you hand back**.

## What earns a test

A test earns its place when both of these hold:

- Break the behaviour, and the test fails.
- Change the internals and keep the behaviour, and the test still passes.

Expected values come from the ticket or a worked example. They never come from running the code or from repeating its logic in the test. Golden files and characterisation tests are the exceptions, each under its own heading below.

## Where tests go

Test at a seam: a boundary callers already use, such as an exported function, a command, an HTTP handler or a message consumer. By default, pick the outermost seam that still runs fast and fails with a clear message, and drive the behaviour through it.

Test unexported code directly when the front door is the wrong place to stand:

- The public function covers so much that a test through it cannot single out the logic in question.
- A bug sits in a corner that is hard to reach or reproduce through the public interface.

Fakes and stubs are fine where they make a test simpler, faster or repeatable. Use the ones the project already has before writing a new one. Assert on what the code under test returns or changes, not on how it called the fake, unless the call is itself the behaviour: a message published, a request sent.

Use the seams the ticket names. If it names none, use the project's testing notes, then the seam the nearest existing test uses. With an engineer, confirm the seams before writing the first test. Unattended, record the seams you chose for the pull request.

## When not to write a test

- The change has no behaviour a caller can observe: a rename, moved code, wiring, configuration, documentation.
- An existing test already fails when this behaviour breaks. Add a case to it. In a table-driven test, add a row.
- The only test you could write fakes the thing under test, or restates its implementation.
- The compiler or a lint already rejects the mistake.

No test is better than a bad one. When you write none, verify the change with a command and keep its output for the pull request.

Do not write a test per function, tests of constructors or accessors, or cases for inputs the ticket does not name and the code has no branch for.

Fuzz and property tests are for parsers, encoders and code with a stated invariant. Benchmarks are for code the ticket calls performance critical.

## The loop

1. Take one acceptance criterion, or the bug.
2. **Red.** Write one test. Run it and watch it fail for the reason you expect. A test of new behaviour that passes first time, or fails for a different reason, is wrong: fix the test before writing any code.
3. **Green.** Write the least code that passes it. Write nothing for the next criterion.
4. **Refactor.** With the tests green, leave the code this change touches better than you found it, then run the tests again.
5. Take the next criterion.

When the last criterion is done, run the project's check command, or the whole test suite when the notes name none, and fix what it reports. It covers what the tests you ran along the way leave out, such as the build and the lint.

A bug fix starts with a test that reproduces the bug and fails. Write it wherever the bug can be reproduced most directly, which may be below the public interface. If no cheap test can reach it, reproduce it with a command instead and keep the output from before and after the fix.

## Refactoring stays inside the change

The Boy Scout Rule: leave the campsite cleaner than you found it. The campsite is the code this change edits.

- Refactor only functions and files the change already edits. Code it merely reads or calls is a separate ticket. Name it in the pull request if it needs one.
- Behaviour does not change, and no test's expectation changes.
- Better means simpler to read or smaller: duplication removed, a misleading name fixed, something the change made awkward put right. Adding an abstraction, a layer or an option is not tidying.
- Tests are green before the refactor and green after it.

## Characterisation tests

When the ticket changes existing behaviour that no test protects, first write a test that records what the code does today. It passes first time, and for this kind of test that is correct. Then change its expectation to what the ticket asks for, watch it fail, and carry on round the loop.

Write one only for behaviour this change could disturb. It records what the code does, not what it should do, so say in the pull request if it pins something that looks wrong.

## Golden files

A golden file is generated by running the code, so nothing independent says it is right until a person reads it.

- Regenerate only the golden files this change is meant to affect. A golden file that changes when the ticket gives no reason for it is a failing test: find the cause.
- Read each regenerated diff before accepting it, and confirm every changed line follows from the ticket.
- List each golden file added or regenerated for the pull request, with what changed in it, so a reviewer validates it.

## Existing tests

Never weaken, skip or delete an existing test to get to green. When the ticket changes behaviour an existing test encodes, change that test's expectation and say so in the pull request.

## What you hand back

When the work is done, end with what the pull request needs, and leave out any line that has nothing to say:

- For each criterion built through the loop, the test's name and the failure line it printed when red.
- The check command you ran and its result.
- For each change that got no test, the command that verified it and its output. For a bug no cheap test could reach, the command's output from before and after the fix.
- The seams you chose, when unattended.
- Each golden file added or regenerated, and what changed in it.
- Each existing test whose expectation changed, and the criterion that changed it.
- Code that needs a refactor in a ticket of its own, and any characterisation test that pins something that looks wrong.
