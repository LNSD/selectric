---
name: code-test
description: Choose the kind of test a change needs before writing one, then run targeted tests with Vitest after format, type-check and lint are green. Defaults to the tests of the edited module; escalates to the whole suite only on explicit signals.
allowed-tools: Bash(just test:*) Bash(just test-mobile:*) Bash(just mobile-loop:*) Bash(just test-mutation:*) Bash(just test-mutation-survivors:*)
---

# Code Testing Skill

Runs project tests with Vitest through `just test` (the `logic` project); Effect code is tested with `@effect/vitest` (`it.effect`).
`just test` passes its arguments to `vitest run`: file paths or directories narrow the run, and `-t <pattern>`
filters by test name.

## Prerequisite

**`/code-format` and `/code-check` must be green first.** If dirty, return to `/code-check` — type and lint errors are faster and cheaper to surface there than through a test run.

## Both suites

For shared tooling, dependency changes and pre-PR sweeps, run both `just test` and `just test-mobile`
(the `mobile` Vitest project; see `test/mobile/README.md`).

## Device journeys

Device behavior is verified on the Android target, not here: use `/android-test`, or `/android-loop` for the
gates, suites and journey in one command.

## Continuous feedback

During mobile work, run `just mobile-loop` (or `--once` for a single pass). It runs the gates and both suites;
see `just --list` and [`scripts/mobile-loop.ts`](scripts/mobile-loop.ts) for what it runs and reports. Both
loops share their gates and rerun-on-save driver in [`scripts/loop.ts`](scripts/loop.ts); `just android-loop`
runs [`scripts/android-loop.ts`](scripts/android-loop.ts) (see `/android-loop`). `mobile-loop` results come from the test
renderer only: report device behavior as unverified, or verify it with `/android-test`.

## Choosing the Kind of Test

Before writing a test, pick every row whose **what changed** describes part of the change, and write a test of
each kind. Technique detail lives in [references/](references/README.md); the table stays the router.

| What changed                                                | Kind of test             | Where                            | Run                       |
|-------------------------------------------------------------|--------------------------|----------------------------------|---------------------------|
| Effect logic: a service, layer, error or pure function      | [Effect test](references/effect.md), `it.effect` | beside the code, or under `test/` | `just test <path>`        |
| A Schema, a decoder or encoder, or a pure function with an invariant | [Property test](references/property.md), `it.prop` | beside the code, or under `test/` | `just test <path>` |
| What a screen shows or how it responds                      | [Screen test](references/screen.md), `renderApp` | `test/mobile/`                   | `just test-mobile <file>` |
| Behaviour only a device can show: launch, native modules, offline | Device journey     | `test/android/`                  | `/android-test`           |
| Launch time or frame timing                                 | Profile run              | none; a measurement, not a test  | `/android-profile`        |

What each kind proves, and what it cannot:

- **Effect test**: a logic branch, decoding or error mapping is right; it renders nothing and says nothing about a screen.
- **Property test**: a stated property holds for every input generated from a Schema, not only the examples an
  author thought of; it needs a property that can be stated.
- **Screen integration test**: the real routes and providers show and react as expected in a test renderer; it says
  nothing about the device, native modules or timing.
- **Device journey**: the installed build behaves on a real Android target; it says nothing about which logic
  branch ran, and a failure rarely names the cause.
- **Profile run**: how long launch or a frame takes on one device and build mode; it proves no behaviour.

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

## Mutation testing

After the tests for a change pass, run `just test-mutation` to check that they kill the mutants in the new code.
It mutates `src/**`, runs both Vitest projects against each mutant and is report-only: it fails only when
Stryker fails or no test ran. Incremental mode reuses the results of mutants whose code and tests did not
change, from `.expo/mutation/incremental.json`; `just test-mutation --force` runs every mutant.

The JSON report at `.expo/mutation/report.json` is the contract; `.expo/mutation/report.html` is for people.
To list the survivors, in the files a change touched or in every file without arguments, run
`just test-mutation-survivors src/<changed-file> ...`.

Kill a survivor in the new code with a new or stronger test of the kind the table above picks. A survivor in a
`StyleSheet` literal is expected: behaviour tests cannot observe it. Leave it.

## Anti-patterns

- Running tests before `/code-check` is green.
- Using `just test` (whole suite) when the change is internal to one module.
- Reporting a run that matched no test as a pass.
- Running `vitest` or `pnpm test` directly instead of `just test` or `just test-mobile`.
- Skipping tests on a behavior change (docs/comments-only is the only acceptable skip).

## Pre-approved commands

Runnable without user permission: `just test` with any paths or filters.

## Next Steps

After tests pass: run `/code-rules-check` on the changeset, then review and commit.
