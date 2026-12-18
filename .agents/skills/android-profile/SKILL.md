---
name: android-profile
description: Time the Android app's cold launch over repeated runs and record a Perfetto trace of a slow launch. Use for any Android startup performance claim, to compare launch time between two revisions, or when asked to profile or trace the app on a device. Needs the Android shell, a target and the current build installed (android-target, android-build)
allowed-tools: Bash(nix develop .#android -c just android-profile*) Bash(nix develop .#android -c just android-trace*)
---

# Android Profile

Profiling needs the Android shell, a target from `/android-target`, and the build of the current source installed
on it through `/android-build`.

```bash
nix develop .#android -c just android-profile               # release build, 10 timed launches after 1 warmup
nix develop .#android -c just android-profile release 20 2  # MODE RUNS WARMUP
nix develop .#android -c just android-trace                 # one Perfetto trace of a cold launch
```

## Launch timing

`android-profile` cold-launches the app RUNS times and records the time to initial display that the activity
manager reports. It refuses when the installed APK is not the build of this source: rebuild and install. Its report,
in `.android-target/profile/`, names the device, OS, build mode, revision, workload, warmup, every raw sample and the
median. A launch that reports no time is a `null` sample, and makes the run fail as inconclusive.

- A report is a `measurement` only for a release build on a physical device; on an emulator or a debug build it is a
  `diagnostic`. Say which in any claim.
- Compare two revisions with the same target, mode, runs and warmup. There is no pass or fail threshold yet.

## Trace a slow launch

`android-trace` records a bounded Perfetto trace of one cold launch and pulls it into `.android-target/profile/`;
open it in [ui.perfetto.dev](https://ui.perfetto.dev). Only the five newest traces are kept, and an interrupted
trace is stopped and deleted on the device. The home screen has no interaction yet, so there is no frame-timing
workload.
