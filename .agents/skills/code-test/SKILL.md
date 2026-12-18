---
name: code-test
description: Run targeted tests with Vitest or Jest after format, type-check and lint are green. Defaults to the tests of the edited module; escalates to the whole suite only on explicit signals.
allowed-tools: Bash(just test:*) Bash(just test-mobile:*) Bash(just mobile-loop:*)
---

# Code Testing Skill

Runs project tests with Vitest through `just test`; Effect code is tested with `@effect/vitest` (`it.effect`).
`just test` passes its arguments to `vitest run`: file paths or directories narrow the run, and `-t <pattern>`
filters by test name.

## Prerequisite

**`/code-format` and `/code-check` must be green first.** If dirty, return to `/code-check` — type and lint errors are faster and cheaper to surface there than through a test run.

## Screen integration

`just test-mobile` runs the screen tests in `test/mobile/` (see its README); `just test-mobile <file>` runs
one. For shared tooling, dependency changes and pre-PR sweeps run both `just test` and `just test-mobile`.

## Device journeys

`just android-test [flow] [mode] [network]` runs a Maestro journey from `test/android/` on this worktree's
Android target, in the Android shell. It needs `just android-start` and `just android-build` first; the
README's Android section states its outcomes and evidence. Report its exit outcome as named, never a
`no-target`, `stale-build` or `missing-tool` run as an app result.

## Continuous feedback

During mobile work, run `just mobile-loop` (or `--once` for a single pass). It runs the gates and both suites;
see `just --list` and `scripts/mobile-loop.ts` for what it runs and reports. Its results come from the test
renderer only: report device behavior as unverified.

## Scope Selection

Pick the first row whose **blast radius** covers the change — the set of code paths a mistake in this change could plausibly break. Broader rows are escalations; invoke them only when a signal pushes the radius outward.

| Blast radius                                             | Command                          |
|----------------------------------------------------------|----------------------------------|
| None (docs/comments only)                                | Skip; state why                  |
| Internal to one module (no exported or shared-type impact) | `just test src/<module>`       |
| One test file                                            | `just test <path/to/file.test.ts>` |
| Reaches callers (other modules may break)                | `just test`                      |

A module is a top-level directory under `src/`.

**Signals that push the radius outward (from "internal" to "reaches callers"):**
- Changed signature or semantics of an exported item (function, type, schema, service, layer, error).
- Edited a module that other modules import, such as the API client or shared schemas.
- Changed `package.json`, `pnpm-lock.yaml`, `tsconfig.json`, `vitest.config.ts` or `biome.json`.

If none fire, the change is internal — the edited module's tests are enough.

**A filter that ran zero tests is no evidence.** Read the summary line: a run reported as passing must have run the tests the change needs.

## Commands

| Command                          | Purpose                                                       |
|----------------------------------|---------------------------------------------------------------|
| `just test src/<module>`         | Default. The tests of one module.                             |
| `just test <file> -t '<name>'`   | One test, by file and name.                                   |
| `just test`                      | The Vitest suite. Reserve for escalations and pre-PR sweeps.   |

## Anti-patterns

- Running tests before `/code-check` is green.
- Using `just test` (whole suite) when the change is internal to one module.
- Reporting a run that matched no test as a pass.
- Running `jest`, `vitest` or `pnpm test` directly instead of `just test`.
- Skipping tests on a behavior change (docs/comments-only is the only acceptable skip).

## Pre-approved commands

Runnable without user permission: `just test` with any paths or filters.

## Next Steps

After tests pass: run `/code-rules-check` on the changeset, then review and commit.
