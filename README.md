<div align="center">

<img src="docs/assets/logo-rounded.svg" alt="Multica Mobile" width="80" />

# Multica Mobile

**A mobile client for [Multica](https://github.com/multica-ai/multica), the AI agent work-management platform.**

[Explore the docs](docs/README.md) · [Report Bug](https://github.com/LNSD/selectrica/issues/new?labels=bug) · [Request Feature](https://github.com/LNSD/selectrica/issues/new?labels=enhancement)

</div>

Selectrica (the project's codename) is an Expo app, written in TypeScript with React Native and expo-router. It talks to a
Multica server over the same HTTP API the `multica` CLI uses, through a client written with
[Effect](https://effect.website).

> [!NOTE]
> Selectrica is at the design stage: the app is a runnable skeleton with no features yet. The requirements and
> the decisions it is built to are recorded in [`docs/arch/`](docs/arch/) as they are made.

## Development

The toolchain (Node.js, [pnpm](https://pnpm.io), [just](https://just.systems) and the commit and docs
checkers) comes from the Nix flake in `flake.nix`. Install [Nix](https://nixos.org/download) with flakes
enabled, then enter the dev shell with `nix develop`, or let [direnv](https://direnv.net) load it from
`.envrc`. In the shell, `just --list` shows the recipes:

```bash
just install   # install the dependencies
just check     # type-check
just lint      # lint
just test      # run the tests
pnpm start     # start the Expo dev server
```

### Android

Building or running the Android app takes a second, opt-in shell, on Linux x86_64 only:
`nix develop .#android`. It adds JDK 17, the Android SDK (platform, build tools, NDK, CMake, emulator and an
x86_64 system image, at the versions the checked-in React Native asks for) and the
[Maestro](https://maestro.dev) CLI. No host Java, SDK or Android Studio is needed, and the default shell
fetches none of it.

The Android SDK is unfree software under the
[Android Software Development Kit License Agreement](https://developer.android.com/studio/terms). Entering
the Android shell accepts that agreement on your behalf, through `android_sdk.accept_license` in `flake.nix`;
do not enter it if you do not accept it. The SDK stays read-only in the Nix store; Gradle, ADB and the emulator
keep their state in `~/.gradle` and `~/.android`.

Before the first build, and whenever something fails, run:

```bash
nix develop .#android -c just android-doctor
```

It prints the resolved tools, versions, SDK paths and Java home, checks them against the checked-in React
Native, and diagnoses KVM access, hardware virtualization, disk space and ADB authorization, each with a
remedy. It changes nothing on the host. A missing emulator or device is reported, not failed: a build needs
neither, and a physical device needs no KVM.

Each worktree owns one Android target, so two worktrees can run side by side:

```bash
nix develop .#android -c just android-start           # boot this worktree's headless emulator
nix develop .#android -c just android-start <serial>  # or select an authorized physical test device
nix develop .#android -c just android-status          # ADB state and boot readiness
nix develop .#android -c just android-stop            # stop the emulator, or release the device
```

The emulator needs KVM; a physical device does not. Each worktree gets its own AVD data, emulator and Metro
ports, logs and run directory under `.android-target/`, and `.android-target/target.env` publishes them, with
the selected `ANDROID_SERIAL`, for install and test commands. Stopping never stops the shared ADB server,
never wipes a physical device and never touches another worktree's emulator. `ANDROID_BOOT_TIMEOUT` (seconds,
default 300) bounds the wait for boot.

#### Build and install

The app's Android ID is `io.github.lnsd.selectrica.dev`, set in `app.json`. The native project in `android/`
is generated from `app.json` by `expo prebuild` on every build and is not in Git, nor is the debug key that
signs the APK.

```bash
nix develop .#android -c just android-build                 # release mode
nix develop .#android -c just android-install <serial>      # serial from `adb devices`
```

`android-build` leaves `dist/android/selectrica-release.apk`, which carries its JavaScript and cold-launches
without Metro, and `dist/android/selectrica-release.json`, its build record: the source revision, whether the
tree was dirty, a fingerprint of the source including uncommitted changes, the build mode, the app ID and the
APK's SHA-256 digest.

`android-install` takes the target's serial and has no default. It refuses, and leaves the device as it was,
when the serial is not one ready device, when the APK does not match its record, or when the record's
fingerprint is not the current source's: an APK built before an edit is never installed as if it held it. It
installs over the existing app, keeping its data; it never uninstalls or clears data, so an app signed with
another key must be removed by hand. It then cold-launches the app and fails if the app is not running a few
seconds later.

#### Edit with Metro

For an interactive edit cycle, build and install the debug mode, which loads its JavaScript from Metro:

```bash
nix develop .#android -c just android-build debug
nix develop .#android -c just android-install <serial> debug
adb -s <serial> reverse tcp:8081 tcp:<port>   # the device's localhost:8081 reaches this worktree's Metro
pnpm exec expo start --port <port>
```

The `adb reverse` line is what ties the device to one worktree: each worktree runs Metro on its own port, and
the device reaches whichever port it is reversed to. An edit under `src/` reloads through Metro with no
rebuild. A change to `app.json`, a config plugin, or a dependency with native code changes the native
project, and needs `android-build` and `android-install` again.

#### Measure launch time

Profiling needs nothing beyond the Android shell, a target from `android-start`, and the build of the current
source installed on it:

```bash
nix develop .#android -c just android-profile               # release build, 10 timed launches after 1 warmup
nix develop .#android -c just android-profile release 20 2  # MODE RUNS WARMUP
nix develop .#android -c just android-trace                 # one Perfetto trace of a cold launch
```

`android-profile` cold-launches the app RUNS times and records the time to initial display that the activity
manager reports. It refuses when the installed APK is not the build of this source. Its report, in
`.android-target/profile/`, names the device, OS, build mode, revision, workload, warmup, every raw sample and
the median. A launch that reports no time is a `null` sample, and makes the run fail as inconclusive. A
report is a `measurement` only for a release build on a physical device; on an emulator or a debug build it
is a `diagnostic`. Compare two revisions with the same target, mode, runs and warmup. There is no pass or
fail threshold yet.

To inspect a slow launch, `android-trace` records a bounded Perfetto trace of one cold launch and pulls it
into the same directory; open it in [ui.perfetto.dev](https://ui.perfetto.dev). Only the five newest traces
are kept, and an interrupted trace is stopped and deleted on the device. The home screen has no interaction
yet, so there is no frame-timing workload.

#### Run a journey on the device

A journey is a [Maestro](https://maestro.dev) flow in `test/android/`. It drives the installed app as a user
would and asserts what is on the screen. `home` cold-launches the app and checks that the `selectrica` title
is visible; journeys are added as screens gain controls. They keep the app's data: no step clears it.

```bash
nix develop .#android -c just android-start                       # or: just android-start <serial>
nix develop .#android -c just android-build
nix develop .#android -c just android-test                        # the home journey, release build
nix develop .#android -c just android-test home release offline   # the same with no network (emulator only)
```

`android-test` runs on the target `android-start` selected and on nothing else. Before it runs the journey it
installs the build of the current source and reads the APK back from the device to check that it holds that
exact build. `NETWORK=offline` turns off Wi-Fi and mobile data on this worktree's emulator and turns them back
on afterwards; it refuses a physical device. `ANDROID_TEST_TIMEOUT` (seconds, default 300) bounds the journey.

Each run leaves its evidence in a new directory under `.android-target/run/tests/`, whatever the outcome:
`summary.json` (journey, outcome, target, build revision, fingerprint and digest, start time and elapsed
seconds), Maestro's JUnit report, log and screenshots, `last-screen.png` (the screen as the run left it, also
when the journey stopped early) and `logcat.txt` (at most 500 of the app's own log lines since the run began,
with credential-like values masked). The directory stays on this machine and out of Git; remove old runs with
`rm -rf .android-target/run/tests`. Do not attach it to an issue or pull request without reading it first.

The exit status names what went wrong, so a broken setup never reads as a failing app, nor as a pass:

| Status | Outcome | Meaning |
|---|---|---|
| 0 | `pass` | The journey passed on the build of this source |
| 1 | `assertion` | The app ran, but the screen was not what the journey expects |
| 2 | `usage` | No such journey, or a bad argument |
| 3 | `no-target` | No target selected, or it is absent, unauthorized or offline, also when it goes away mid-journey |
| 4 | `stale-build` | No build, a build of other source, or a different APK on the device |
| 5 | `crash` | The app crashed or exited during the journey |
| 6 | `timeout` | The journey did not finish in time |
| 7 | `missing-tool` | Not in the Android shell, or a tool is missing |
| 8 | `infrastructure` | Install, ADB or Maestro failed |

Only Maestro failing to reach the device is retried, once. An assertion, a crash or a timeout is never
retried.

To repeat a run independently, for example as a reviewer, check out the same revision in a separate worktree
and run the four commands above there. Compare the `build` and `outcome` in the two `summary.json` files.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Pull requests opened by autonomous
agents are closed without review.

## License

<sup>
Licensed under either of <a href="LICENSE-APACHE">Apache License, Version 2.0</a>
or <a href="LICENSE-MIT">MIT License</a>, at your option.
</sup>

<br>

<sub>
Unless you explicitly state otherwise, any contribution intentionally submitted
for inclusion in this project, as defined in the Apache-2.0 license, shall be
dual-licensed as above, without any additional terms or conditions.
</sub>
