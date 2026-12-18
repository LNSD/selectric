---
name: android-test
description: Run a Maestro journey on this worktree's Android target, read its evidence, and tell an app failure from a broken setup by its exit outcome (assertion, crash, timeout, stale build, missing target or tool). Use to verify device behavior, when code-test or mobile-loop leaves device behavior unverified, when android-test fails, or to repeat a run as a reviewer. Needs the Android shell, a target and a build (android-target, android-build)
allowed-tools: Bash(nix develop .#android -c just android-test*) Bash(rm -rf .android-target/run/tests)
---

# Android Test

A journey is a [Maestro](https://maestro.dev) flow in `test/android/`. It drives the installed app as a user would
and asserts what is on the screen. `home` cold-launches the app and checks that the `selectrica` title is visible;
journeys are added as screens gain controls. They keep the app's data: no step clears it.

## Run a journey

Start a target with `/android-target` and build with `/android-build` first.

```bash
nix develop .#android -c just android-test                        # the home journey, release build
nix develop .#android -c just android-test home release offline   # the same with no network (emulator only)
```

`android-test [flow] [mode] [network]` runs on the target `android-start` selected and on nothing else. Before the
journey it installs the build of the current source and reads the APK back from the device to check that it holds
that exact build. `offline` turns off Wi-Fi and mobile data on this worktree's emulator and back on afterwards; it
refuses a physical device. `ANDROID_TEST_TIMEOUT` (seconds, default 300) bounds the journey.

## Read the outcome

The exit status names what went wrong, so a broken setup never reads as a failing app, nor as a pass. Report the
outcome by name; only `pass`, `assertion` and `crash` say anything about the app.

| Status | Outcome | Meaning | Next step |
|---|---|---|---|
| 0 | `pass` | The journey passed on the build of this source | Report verified, with the build revision |
| 1 | `assertion` | The app ran, but the screen was not what the journey expects | An app result: read `last-screen.png` and the Maestro log |
| 2 | `usage` | No such journey, or a bad argument | Fix the command |
| 3 | `no-target` | No target selected, or it is absent, unauthorized or offline, also when it goes away mid-journey | `/android-target`: status, then start |
| 4 | `stale-build` | No build, a build of other source, or a different APK on the device | Rebuild with `/android-build` |
| 5 | `crash` | The app crashed or exited during the journey | An app result: read `logcat.txt` |
| 6 | `timeout` | The journey did not finish in time | Read `last-screen.png`, then report it as unverified |
| 7 | `missing-tool` | Not in the Android shell, or a tool is missing | Run `android-doctor` (`/android-target`) |
| 8 | `infrastructure` | Install, ADB or Maestro failed | Read the log; report it as unverified, not failed |

Only Maestro failing to reach the device is retried, once. An assertion, a crash or a timeout is never retried.

## Evidence

Each run leaves its evidence in a new directory under `.android-target/run/tests/`, whatever the outcome:

- `summary.json`: journey, outcome, target, build revision, fingerprint and digest, start time and elapsed seconds;
- Maestro's JUnit report, log and screenshots;
- `last-screen.png`: the screen as the run left it, also when the journey stopped early;
- `logcat.txt`: at most 500 of the app's own log lines since the run began, with credential-like values masked.

The directory stays on this machine and out of Git; remove old runs with `rm -rf .android-target/run/tests`. Read a
file before attaching it to an issue or pull request, and attach only what is safe for that audience.

## Repeat a run as a reviewer

Check out the same revision in a separate worktree, start a target and build there, then run the same `android-test`
command. Compare the `build` and `outcome` in the two `summary.json` files.