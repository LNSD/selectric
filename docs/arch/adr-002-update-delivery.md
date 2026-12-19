---
name: "adr-002-update-delivery"
description: "Updates are delivered with expo-updates and Expo's hosted Expo Update service on its Free plan, to locally built Android binaries matched by the fingerprint runtime version, published by CI to one channel with each semver-tagged release, and applied at the next cold start and later while the app is in the background."
type: "adr"
status: "proposed"
---

# Update Delivery

## Context

[prd-001](prd-001-app-updates.md) asks that a released change needing no new install reaches the installed app
without a cable (FR-001), at no cost to launch or offline use (FR-002, FR-004, NFR-001), silently (FR-005,
FR-013), never by a restart in the user's hands (FR-006, FR-008, FR-009, NFR-002), never onto an incompatible
build (FR-011), and never into a build with updates switched off (FR-012). At the owner's request, not yet
accepted, it also asks that the app tell the user to upgrade when a release needs a new install (FR-016).

The app is an Expo app. Its Android binary is built locally in the Nix shell, by `expo prebuild` and Gradle, and
installed over adb; no build service is used. In Expo terms, a change that needs no new install is a change to
the JavaScript bundle and its assets, and a change that needs one is a change to the native layer.

Expo's update client, `expo-updates`, speaks the Expo Updates protocol to any conforming server. Expo runs one as
a hosted service. **This record calls it Expo Update**, its current name; it was called EAS Update, and the `eas`
CLI, `eas.json` and the documentation URLs still use that name.

The protocol puts duties on the server: its responses carry `expo-protocol-version: 1` and a short
`cache-control`, and it picks each response's `content-type` by negotiating with the client's `accept` header,
among `application/expo+json`, `application/json` and `multipart/mixed`.

## Alternatives Considered

Each alternative is described as the user would meet it, since every one of them delivers the same bundle.

- **Install over a cable only, as today.** The user meets a change only after a visit to the desk. Rejected:
  it is the problem [prd-001](prd-001-app-updates.md) exists to solve.
- **GitHub release assets as the host.** If it worked, the user would see the same thing as with Expo Update.
  Serving the protocol from release assets needs a manifest endpoint and a publishing script of the project's
  own besides the assets, which is the cost of the next alternative. Rejected for that cost; a later move stays
  possible, as Consequences states.
- **A self-run server implementing the Expo Updates protocol.** The user would see the same thing, provided the
  server stays up; when it is down, the user silently keeps the old version, as with any host. The maintainer
  would own hosting, storage, uptime and the server's code, in exchange for keeping the bundles off Expo's
  infrastructure. Rejected: more to own and no gain for the user at the app's scale.
- **Expo Update on a paid plan, with end-to-end code signing.** The user would see the same thing, with updates
  authenticated as the project's own. Rejected for now: signing requires the Production plan or higher, and the
  app's scale does not justify its cost.

## Decision

1. **`expo-updates` in the app, served by Expo Update on the Free plan.** The app holds one Expo Update project,
   and `updates.url` points at it.
2. **Binaries stay local.** The Android binary is still built by the project's build recipe in the Nix shell,
   with no Expo build service. Since no build service sets the channel, the app sends it in the
   `expo-channel-name` request header, set through `updates.requestHeaders` in the app config, which `expo
   prebuild` writes into the native project. `eas-cli` comes from the pinned toolchain, not a global install.
3. **The runtime version comes from the `fingerprint` policy**, so that an update reaches only binaries with the
   same native layer (FR-011). Expo's documentation does not say whether the policy holds for a binary built
   without its build service. **This is unproven, and the first change that adds `expo-updates` must prove it**:
   the runtime version `eas update` computes for a source equals the one embedded in the updates-enabled binary
   of that source, the kind of build a published update targets. If it does not hold, the decision is reopened;
   the policy is not switched silently.
4. **One channel, published by CI with each semver-tagged release** (FR-001). Merges to `main` and pull requests
   publish nothing by themselves. Each update's message names its commit. A release that changes the native layer
   still publishes, for a runtime version no installed binary has yet; CI states that runtime version so it is
   plain that a new binary is needed.
   - *Publishing a release* is the maintainers' act, pushing the semver tag. *The release's update* is the update
     CI publishes from that tag afterwards. Delivery is counted from the second, as prd-001 SC-001 states.
   - *Open for the owner:* which semver tags publish: a tag on a commit in `main` only, and whether pre-release
     tags publish. Like the release cadence, this record does not settle it.
   - *Proposal, awaiting the owner:* only a semver tag on a commit in `main` publishes, and a pre-release tag such
     as `v1.3.0-rc.1` publishes nothing. A tag on a commit outside `main` would send code that was never merged,
     and so never reviewed, to every phone. A release candidate has no separate audience under one release line,
     so publishing it would make it the release.
   - *Refinement, awaiting the owner's confirmation:* CI publishes only after the tests for the tagged commit
     have passed, so a release whose tests fail publishes nothing. prd-001 lists it under Open Questions.
     *Proposal, awaiting the owner:* confirm this gate as the rule for every release.
5. **Applying, first step: the library default.** The client checks at launch and downloads without blocking it
   (`checkAutomatically: ON_LOAD`, `fallbackToCacheTimeout: 0`), and the downloaded update runs at the next cold
   start (FR-002, FR-003). A user therefore meets an update on the second cold start after it is published.
6. **Applying, second step: in the background.** The library still runs a downloaded update at the next cold
   start (FR-003):
   - *Refinement, awaiting the owner's confirmation:* this step replaces the first step's automatic check, and the
     app checks with `checkForUpdateAsync()` after its first screen shows instead (FR-002), so that every check is
     the app's own and two never run at one launch. The decided step only adds a check on return to the
     foreground.
   - The app checks when it returns to the foreground (FR-007). *Refinement, awaiting the owner's confirmation:* only
     after a stay in the background longer than a check threshold; with no threshold, every return checks. It
     downloads with `fetchUpdateAsync()`. *Open, awaiting the owner's confirmation:* no check runs while a downloaded
     update waits to be applied.
   - It never checks in a loop, since Expo may rate-limit update requests.
   - It calls `reloadAsync()` only while in the background, once it has stayed there longer than the reload
     threshold, never while in the foreground (FR-006, FR-008). Both thresholds are open; prd-001 lists them.
   - *Open: what starts the reload.* No documentation shows the app's JavaScript, or a timer it starts, running
     while the app is in the background on Android, and Android tells apps to stop work once their process is
     cached. Measuring the stay on return is no trigger either: by then the app is in the foreground, where
     FR-006 forbids a reload. The one documented route for background work is `expo-background-task`, which runs
     through WorkManager at intervals of at least 15 minutes, at a time the system picks, never while the app is
     in the foreground, and only with enough battery and a connection. That route cannot meet a reload threshold
     in seconds or minutes, and whether a reload run from it leaves the app on the new bundle is not documented.
   - Before reloading, the app flushes the user's input that it has not yet saved; if the flush fails, it does
     not reload, and tries again at the next stay in the background longer than the reload threshold (FR-009,
     NFR-002).
   - A rollback directive to the embedded update is applied as an update is (FR-010).
   - Every failure of a check, a download, a flush or a reload is silent and leaves the running version (FR-005,
     FR-013).
   - Expo marks `reloadAsync()` in the background as experimental and advises monitoring for crashes, and it
     advises reloading only after the app has been inactive for some time; the reload threshold is that time.
   - *Proposal, awaiting the owner: what starts the reload.* The app switches to the waiting update when it
     leaves the foreground, on its own change of state, with no reload threshold; a stay that FR-009 holds, or a
     trip to another app that the app itself started, does not switch. The cost: a brief trip away, such as a
     glance at a message, lands the user on the new version on return. Whether a reload started at that moment
     leaves the app on the new update on Android is unproven; the first implementation proves it on a device, and
     if it does not, the update runs at the next cold start (FR-003) and this record is reopened.
   - *Proposal, awaiting the owner: the check threshold.* 15 minutes. No public source sets this value; it is a
     judgement, and the owner may pick another.
7. **Updates are switched on or off per build, when it is built** (FR-012). The build recipe takes the switch, and a
   build with it off is built with `updates.enabled: false`, so it runs only the code and assets bundled at build
   time, and every update call rejects. A build made for tests or measurements never loads a remote update:
   development, test and measurement builds are built with updates off, and a build made to be used is built with
   them on. The build record states whether updates are on, the channel and the runtime version.
   - *Refinement, awaiting the owner's confirmation:* off is the default for those builds rather than a rule
     without exception, so that the offline journeys of prd-001 SC-004 and the launch measurement of NFR-001 can
     run on an updates-enabled build with no update loaded.
   - *Proposal, awaiting the owner:* a comparison run may use an updates-enabled build whose `expo-channel-name`
     names a channel nothing is ever published to, provided the run records that the build launched its embedded
     update. Such a build still never loads a remote update, but the proposal adds a second channel beside the one
     of decision 4, which prd-001 otherwise keeps out of scope.

## Consequences

- **A released JavaScript change reaches the phone without a cable.** With the first step alone, it shows at the
  second cold start after publishing. With the second, it takes two stays in the background: the return from
  the first, longer than the check threshold, downloads the update, and the second, longer than the reload
  threshold, applies it.
- **Accepted cost: a merged change waits for the next release.** A fix merged to `main` reaches no phone until a
  release that contains it is published, so how quickly fixes arrive depends on the release schedule.
- **A native change still needs a new binary and an install.** Until then the installed app keeps running its
  current version, since no update for its runtime version is published (FR-011).
- **Accepted cost: an old binary is stranded.** After a native change, every later update targets the new runtime
  version, so a binary built before it receives no update at all until a new binary is installed. How much this
  costs the user depends on prd-001 FR-016, the owner's request that the app tell the user to upgrade, which is
  not yet accepted. Without it, the user is not told, and CI's statement of the runtime version is the
  maintainer's only signal. With it, the app must learn that a published release needs a new install; how it
  learns is open, and no decision here provides it. A proposal awaiting the owner follows under Proposed
  Detection of a New Install.
- **Accepted cost: a bad update reaches every compatible phone, and nothing in this design recovers from it
  automatically.** The route is a revert merged to `main` and published in a release, which arrives like any update.
  Otherwise a project member with rights to release updates (the role is inferred, not documented for rollback)
  issues a rollback with `eas update:rollback`: either a republish of an earlier update, which clients download as
  an ordinary update, or a directive back to the embedded update, also available as
  `eas update:roll-back-to-embedded`. Whether rollbacks are available on the Free plan is open.
- **Accepted cost: the shipped binary is not the one the journeys run against.** The device journeys run on a
  build with updates off, as decision 7 requires, while the phone in use runs one with updates on. The two differ
  in their update configuration. If the refinement of decision 7 is confirmed, only the checks that need it run
  on the updates-enabled kind: the offline journeys of prd-001 SC-004 and the launch measurement of NFR-001, both
  with no update loaded. If the owner keeps the rule that such builds never load updates, no journey or
  measurement runs on the updates-enabled kind, and the binary that ships is never tested on a device.
- **Expo holds the bundles and the update history.** Moving to another host later needs at least a change of
  `updates.url`, and so a new binary.
- **Updates are not code-signed end to end.** Expo's signing needs the Production plan or higher; the Starter
  plan does not include it. Without it, the client still checks every asset's hash against the manifest, but the
  manifest itself is not authenticated: a corrupted asset is caught, a substituted manifest is not. Expo, its CDN
  and the network between are trusted.
- **The Free plan bounds use.** It allows 1,000 update monthly active users, an install that downloads at least
  one update in the billing period, and 100 GiB of global edge bandwidth, with no overage billing. What happens to
  delivery beyond those limits is not documented; it is listed under Open Questions. The app's few phones sit far
  below them.
- **Built-in error recovery is outside the app's control.** When a new update fails before its first screen on
  its first start, the library may reload the app on a newer update or roll back to the last one that started;
  after content has shown, the app crashes and the next start may run a newer update. Expo states this behaviour
  may change. The guarantee of FR-006 is the app's own, and does not extend to it.
- **The background reload is a documented experimental path.** Crashes after a background reload are watched for
  when the second step lands.
- **Builds for tests stay reproducible.** A test result on a build with updates off always belongs to the bundle
  the build was made from, whatever has been published.

## Proposed Detection of a New Install

*Proposal, awaiting the owner.* It answers prd-001 FR-016 only if the owner accepts that requirement.

- **The proposal.** Each release publishes a small public record beside it: the release's version, the runtime
  version it needs, and where its build can be downloaded. The app reads the record, compares its runtime version
  with its own, and shows the notice of FR-016 when they differ.
- **Rejected: the update service alone.** Expo describes the runtime version as what guarantees compatibility
  between a build's native code and an update, and a build asks only for updates of its own runtime version. A
  release made for another runtime version is not offered to it, and no documented answer says that one exists.
  The app therefore needs a second source to compare against.
- **Rejected: a bare "new install needed" flag.** Such a flag is true for some installed builds and false for
  others, and someone has to set it. A runtime version is computed, so each build can judge the record itself.
- **Rejected: comparing version numbers.** Between publishing a release and the publish of the release's update,
  the app would see a newer release with no update yet, and show a false notice. Comparing runtime versions has no
  such window.
- **Where the record lives** is open. A file attached to each release is one option: GitHub gives a stable address
  for an asset of the latest release, `/releases/latest/download/<asset-name>`.
- **Costs.** The app contacts a second service, and the notice is only as fresh as the app's last successful read
  of the record. A failed read shows nothing (FR-005).
- **Open dependency: where the notice's action leads.** Today a binary reaches the phone only over adb, and
  distributing builds is out of scope. Android accepts an update only from a build signed with the same key as the
  installed app, so a binary the user can download needs a stable signing key, and release signing is out of scope
  too.
- *Proposal, awaiting the owner:* the notice's action opens the release's page, and a button that installs the
  new build is left to a separate requirement.

## Open Questions

- Whether the `fingerprint` runtime version matches between `eas update` and a locally built updates-enabled
  binary. Decision 3 depends on it, and the first implementation proves it or reopens this record.
- What Expo Update does to delivery for an account past the Free plan's 1,000 update monthly active users or
  100 GiB of bandwidth.
- Whether there is a check threshold at all, or every return to the foreground checks, and how long it is; the
  reload threshold; and whether a brief switch to another app may trigger a reload, from decision 6. prd-001
  holds them as open questions. With no check threshold, a member who leaves and returns while a check or its
  download is still running starts a second one, so the app then needs a rule that one check runs at a time;
  with a threshold, the overlap needs a stay longer than it during a check.
- Whether the second step of decision 6 replaces the automatic launch check with the app's own check.
- Whether off is only the default for development, test and measurement builds, in decision 7, and whether a
  comparison run may use an updates-enabled build on a channel nothing is ever published to.
- Whether the test gate of decision 4 is confirmed.
- How often releases are published. The release schedule is the owner's, and this record does not set it.
- Which semver tags publish, in decision 4: a tag on a commit in `main` only, and whether pre-release tags
  publish. The proposal in decision 4, `main` only and no pre-release tags, awaits the owner.
- How the app learns that a published release needs a new install, which prd-001 FR-016 requires once the
  owner accepts it. The proposal under Proposed Detection of a New Install awaits the owner, and where its record
  lives is open.
- Where the action of the FR-016 notice leads: it needs a way to distribute builds and a stable release signing
  key, both out of scope today.
- Whether no check runs while a downloaded update waits, in decision 6. If it is confirmed, a user whose flush
  fails every time stays on the waiting update and receives no newer one.
- What starts the reload in decision 6, given that the documented background route cannot meet a short reload
  threshold. Decision 6 carries a proposal: switch when the app leaves the foreground.
- Whether the app should check and download during a stay in the background, through `expo-background-task`, so
  that one stay brings an update instead of two. It is an option for the owner, not a decision.
- Where the user lands after a background reload, prd-001 FR-015. Returning to the screen they left needs the app
  to save and restore its own state, which no decision here provides; landing on the first screen breaks the
  PRD's goal that updates are invisible when they work. *Proposal, awaiting the owner:* return to the screen the
  user left, with the input the app had saved, but not the scroll position or open menus.
- Whether rollbacks, to an earlier update or to the embedded one, are available on the Free plan.

## References

- [prd-001](prd-001-app-updates.md) - Source: The requirements this decision answers
- [App config reference](https://docs.expo.dev/versions/latest/config/app/) - Source: `updates.enabled`,
  `fallbackToCacheTimeout` and `updates.url`
- [Get started with Expo Update](https://docs.expo.dev/eas-update/getting-started/) - Source: The channel request
  header, written into the native project by `expo prebuild`
- [Manage branches and channels with EAS CLI](https://docs.expo.dev/eas-update/eas-cli/) - Source: The republish
  and roll-back-to-embedded commands
- [Expo Updates v1 protocol](https://docs.expo.dev/technical-specs/expo-updates-1/) - Source: What a conforming
  update server must send
- [Using Expo Update without other Expo services](https://docs.expo.dev/eas-update/standalone-service/) - Source:
  The channel header for binaries built without Expo's build service
- [expo-updates reference](https://docs.expo.dev/versions/latest/sdk/updates/) - Source: The default apply
  behaviour, the check, fetch and reload calls, and the rate limit
- [Downloading updates](https://docs.expo.dev/eas-update/download-updates/) - Source: The experimental background
  reload
- [Runtime versions](https://docs.expo.dev/eas-update/runtime-versions/) - Source: The `fingerprint` policy, and
  the runtime version as the compatibility guarantee the detection proposal compares
- [Linking to releases](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases) -
  Source: The stable address of the latest release's asset
- [Sign your app](https://developer.android.com/studio/publish/app-signing) - Source: Android accepts an update only
  from a build signed with the installed app's key
- [Error recovery](https://docs.expo.dev/eas-update/error-recovery/) - Source: The built-in recovery from a broken
  update
- [End-to-end code signing](https://docs.expo.dev/eas-update/code-signing/) - Source: The plans that include
  signing
- [Rollbacks](https://docs.expo.dev/eas-update/rollbacks/) - Source: How a rollback is issued
- [expo-background-task](https://docs.expo.dev/versions/latest/sdk/background-task/) - Source: The documented
  route for background work and its limits on Android
- [Processes and app lifecycle](https://developer.android.com/guide/components/activities/process-lifecycle) -
  Source: Android's rule that a cached process stops its work
- [Expo pricing](https://expo.dev/pricing) - Source: The Free plan's limits
