---
name: "prd-001-app-updates"
description: "App updates: a released change that needs no new install reaches the app already on the phone, without a cable, a reinstall, a slower launch or a restart in the user's hands."
type: "prd"
status: "draft"
---

# App Updates

## Problem

Selectrica is used away from the desk, but a change reaches the phone only from the desk: someone builds the app,
connects the phone and installs the new build over a cable. Between those visits, the phone runs whatever was
installed last, so a fix merged in the morning stays off the phone until the next time it is plugged in.

The user of the app and the maintainer who merges changes are the same small group of people, and the cost
falls on both: the user carries old behaviour around, and the maintainer cannot see a change on a real phone in
real use without a cable. Most changes touch only the app's own code and assets, and need no new install. They
should reach the phone with no step beyond publishing a release, with the phone's experience unchanged in every
other way.

## Goals

- A released change that needs no new install is running on the phone that already had the app, with no cable
  and no reinstall.
- Updates cost the user nothing: launch is no slower, the app works offline as before, and nothing the user has
  entered is lost.
- Updates are invisible when they work and when they fail: no screen, no prompt, no error. The one exception
  requested is the upgrade notice of FR-016, for a release the installed app cannot receive.
- A build with updates switched off runs exactly the code it was built from, so a test of it belongs to its
  source.

## Non-Goals

- Updating the part of the app that only a new install can change. Such a change still needs a new build and an
  install; this feature only makes sure the installed app is not broken by it, and, at the owner's request
  (FR-016, not yet accepted), that the user is told to upgrade.
- An update screen, a prompt, a settings entry or a manual "check now" control. Each adds surface to a small app
  for a moment the user should never have to notice. The one exception is the upgrade notice of FR-016, which the
  owner requested for a release the installed app cannot receive, and which changes this scope once accepted.
- Showing the user which version or update is running. There is no place in the app for it yet; where it goes is
  an open question, not part of this feature.
- Staged rollouts and more than one release line. There is one group of users and one line of changes.
- A way for the user to undo an update. A change is withdrawn from the project's side, as Edge Cases describes,
  and a control for it would be surface the user should never need.
- iOS and store distribution. The app is built and installed for Android only.
- Proving to the phone who produced an update, beyond the integrity the delivery itself provides. That costs a
  paid service tier, which the scale of the app does not justify now.

## User Stories

### US-1: Receive a released change without a cable (P1)

As a member who uses selectrica on their phone, I want a released change to reach the app I already have, so that
the phone in my hand runs the latest app without a trip to the desk.

**Independent test:** Install an update-enabled build, merge a visible change that needs no new install, publish a
release that contains it and wait until the release's update is published (whether that waits for the tests is
open; see FR-001), then open the app with a connection, close it fully and open it again.

```gherkin
Scenario: A release is published while the app is closed
  Given a phone with an update-enabled build of the app installed
  And a release with a visible change that needs no new install has been published since
  And the release's update has been published (see FR-001)
  When the member opens the app with a connection, closes it fully and opens it again
  Then the app shows the change
  And no cable was connected and nothing was reinstalled
```

```gherkin
Scenario: The update cannot be fetched
  Given a phone with an update-enabled build of the app installed
  And a release has been published since
  When the member opens the app while the update service cannot be reached
  Then the app opens and works as it did before
  And no message about updates appears
```

### US-2: Open the app as before, online or offline (P1)

As a member who opens selectrica for a few seconds at a time, I want the app to open as fast as it always did,
so that updates never cost me a glance.

**Independent test:** Compare the launch of an update-enabled build with a build with updates switched off, with
the network on and with it off, and with no compatible update downloaded.

```gherkin
Scenario: The phone is offline
  Given a phone with an update-enabled build of the app installed
  And no update has been downloaded
  And the phone has no connection
  When the member opens the app
  Then the app opens to its first screen as a build with updates switched off does
```

```gherkin
Scenario: An update is available at launch
  Given a phone with an update-enabled build of the app installed
  And a release with a visible change is published, and its update has been published but not yet downloaded
  When the member opens the app
  Then the first screen shows without waiting for the update
  And the app shows the version it ran before
```

### US-3: Run tests against the code they were built from (P1)

As the maintainer who tests and measures the app, I want a build with updates switched off to ignore them, so
that every result belongs to the source it was built from.

**Independent test:** Publish an update for a given source, then build that same source with updates switched
off, install it and open it twice.

```gherkin
Scenario: An update exists for the build's source
  Given an update has been published for the same source
  And a build of that source with updates switched off is installed
  When the maintainer opens the app, closes it fully and opens it again
  Then the app shows the code it was built from
```

### US-4: Get the update without restarting the app by hand (P2)

As a member who leaves selectrica open for days, I want an update to arrive while the app is out of sight, so
that I run the latest app without ever restarting it myself.

This story's priority and its acceptance rest on an open question: what starts the switch while the app is out
of sight (FR-008, SC-002). Until it is settled, the story has no confirmed route to the user. *Proposed by Sage,
awaiting LNSD's acceptance:* the switch happens when the app leaves the foreground, with no reload threshold. The
story would then read: the member returns after 15 minutes or more in the background, which starts a check and a
download; once the update has downloaded, the member leaves the app and returns, and sees the change. The
scenarios below keep the current thresholds until the owner accepts.

**Independent test:** With the app open, publish a release with a visible change and wait until its update is
published, then send the app to the background for longer
than the check threshold and bring it back, then send it to the background for longer than the reload threshold
and bring it back again.

```gherkin
Scenario: An update arrives while the app stays open
  Given the app is open on the phone
  And a release with a visible change is published, and its update has been published
  When the member sends the app to the background for longer than the check threshold and brings it back
  And later sends it to the background for longer than the reload threshold and brings it back
  Then the app shows the change
  And the member did not close or restart the app
```

```gherkin
Scenario: The member is typing when the update is ready
  Given the app is open and the member is entering text
  And an update has been downloaded
  When the member keeps using the app
  Then the app does not restart while it is in front of the member
  And the text the member entered stays where it is
```

```gherkin
Scenario: The member's input cannot be saved before the switch
  Given an update has been downloaded
  And something the member entered has not been saved yet
  When the member sends the app to the background and saving fails
  Then the app keeps its current version
  And the member finds their input where they left it on return
```

### US-5: Keep working after a change that needs a new install (P3)

As a member, I want the installed app to keep working when a released change needs a new install, and to be
told that I need to upgrade, so that a change I cannot receive yet never breaks the app I have nor leaves me on
an old version without knowing.

**Independent test:** Publish a release with a change that needs a new install, then open the update-enabled build
installed before it, twice.

```gherkin
Scenario: The released change needs a new install
  Given a phone with an update-enabled build of the app installed
  And a release with a change that needs a new install has been published since
  When the member opens the app, closes it fully and opens it again
  Then the app runs the version it ran before
  And the app tells the member that an upgrade is needed and that updates stop until they install it (FR-016)
```

```gherkin
Scenario: A later change follows the one that needs a new install
  Given a phone whose installed build predates a change that needs a new install
  And a later release with a change that needs no new install has been published after it
  When the member opens the app, closes it fully and opens it again
  Then the app still runs the version it ran before
  And the app still tells the member that an upgrade is needed (FR-016)
```

## Requirements

- **FR-001:** WHEN a release that contains a change needing no new install is published and its tests pass, THE
  SYSTEM SHALL make the change available to every installed update-enabled build it is compatible with, with no step
  by a person beyond publishing the release [NEEDS CLARIFICATION: the test gate refines the decision to publish with
  each release; is it confirmed? How often releases are published is also open. Proposed by Sage, awaiting LNSD's
  acceptance: see Open Questions].
- **FR-002:** WHEN the app starts, THE SYSTEM SHALL show its first screen without waiting for an update check or
  download.
- **FR-003:** WHEN the app starts and an update was downloaded in an earlier run, THE SYSTEM SHALL run that
  update.
- **FR-004:** WHILE the phone has no connection, THE SYSTEM SHALL start and behave as a build with updates
  switched off does, apart from running an update downloaded before the connection was lost.
- **FR-005:** IF an update check, a download or a switch to an update fails, THEN THE SYSTEM SHALL keep running the
  version it was running, and show the user nothing about it.
- **FR-006:** WHILE the app is in the foreground, THE SYSTEM SHALL NOT restart or switch version on account of
  its own update checks. This covers the app's own update behaviour only: see the recovery case under Edge Cases.
- **FR-007:** WHEN the app returns to the foreground after a stay in the background longer than the check threshold,
  and no downloaded update is waiting to be applied, THE SYSTEM SHALL check for an update [NEEDS CLARIFICATION: the
  check threshold refines the decision to check on return to the foreground; is there one and how long is it, or is
  there no threshold, so that every return checks? Proposed by Sage, awaiting LNSD's acceptance: see Open
  Questions].
- **FR-008:** WHEN an update has been downloaded and the app has stayed in the background longer than the reload
  threshold, THE SYSTEM SHALL switch to the update before the user next sees the app, unless FR-009 applies
  [NEEDS CLARIFICATION: how long is the reload threshold, and may a brief switch to another app trigger the
  reload at all? Proposed by Sage, awaiting LNSD's acceptance: see Open Questions].
- **FR-009:** IF something the user entered cannot be saved before a switch to an update, THEN THE SYSTEM SHALL NOT
  switch, and SHALL try again on the app's next stay in the background longer than the reload threshold
  [NEEDS CLARIFICATION: Proposed by Sage, awaiting LNSD's acceptance: see Open Questions].
- **FR-010:** WHEN the update service directs installed builds back to the version built into them, THE SYSTEM
  SHALL apply it as it applies an update.
- **FR-011:** IF a published update is not compatible with the installed build, THEN THE SYSTEM SHALL NOT load
  it, and SHALL keep running the version it was running.
- **FR-012:** WHERE a build has updates switched off when it is built, THE SYSTEM SHALL never check for or load an
  update, and SHALL run only the code it was built with.
- **FR-013:** THE SYSTEM SHALL show no screen, prompt, setting or message about updates, apart from the upgrade
  notice of FR-016.
- **FR-015:** WHEN the user returns to the app after it switched to an update in the background, THE SYSTEM SHALL
  show [NEEDS CLARIFICATION: the screen the user left, or the first screen, as an accepted cost? Proposed by Sage,
  awaiting LNSD's acceptance: see Open Questions].
- **FR-016:** WHEN a published release needs a new install that the installed build does not have, THE SYSTEM SHALL
  tell the user that an upgrade is needed and that updates stop until they install it [NEEDS CLARIFICATION: this is
  the owner's product request, not yet accepted; the wording, where the notice appears and whether the user can
  dismiss it are open, and so is where the notice's action leads, which needs a way to get a new build that this
  feature does not provide. Proposed by Sage, awaiting LNSD's acceptance: see Open Questions].
- **NFR-001:** THE SYSTEM SHALL show the first rendered screen of an update-enabled build, with no update
  downloaded, no more than 100 ms later than a build of the same source with updates switched off. Each build's time
  is the median of at least 10 cold launches on the same phone, with the network on and again with it off, and the
  timing stops when the first screen is rendered [NEEDS CLARIFICATION: the 100 ms is a proposal awaiting the owner,
  based on the published limit for a response that feels instantaneous; the measurement runs on an update-enabled
  build only if the FR-012 open question allows it. Proposed by Sage, awaiting LNSD's acceptance: see Open
  Questions].
- **NFR-002:** THE SYSTEM SHALL lose none of the user's input across a switch to an update. Input is anything the
  user typed, selected or submitted in the app that the app has not yet saved.

## Edge Cases

- **An update that fails at its first start.** If a new update fails before the app shows its first screen on its
  first start, the update mechanism may on its own restart the app on another version, or return to the last
  version that started. If the update fails after content has shown, the app may close with the error and run a
  newer update on its next start. This recovery is outside the app's own update behaviour, so FR-006 does not
  cover it, and its provider states that it may change. The user may therefore see one restart they did not ask
  for, only after a broken update.
- **A release that needs a new install still has its update published.** The update exists, but no installed
  build is compatible with it, so FR-011 keeps every phone on the version it runs, and FR-016 tells the user an
  upgrade is needed.
- **An installed build is stranded after a change that needs a new install.** Every later update is made for the
  new kind of build, so a build installed before that change receives none of them. It keeps running its current
  version until someone installs a new build. The app tells the user that an upgrade is needed and that updates
  stop until they install it (FR-016, the owner's request, not yet accepted); the maintainer also learns it from
  the publishing step's report, which says that a new build is needed.
- **A bad update that starts but breaks the app's use.** It reaches every compatible phone. The maintainer recovers
  by merging a revert and publishing it in a release, which arrives like any other update, within the same number of
  starts, and after its tests pass if the test gate of FR-001 is confirmed. Directing builds back to the version
  built into them (FR-010), or republishing an earlier update, is the other route: a project member with rights to
  release updates issues it (the role is inferred, not documented for rollback), and no automated step in this
  feature does. Whether the free tier of the update service allows it is open.
- **The app is killed while in the background.** The next start is a normal start, and FR-003 runs any update
  already downloaded.
- **Two releases have their updates published before the app checks.** The app receives only the latest one.
- **A change is merged but not yet released.** It does not reach any phone until a release that contains it is
  published, however long that takes.

## Key Entities

- **Build:** what is installed on the phone. It holds the part of the app only a new install can change, and the
  code it was built with. Whether updates are on is fixed when it is built: an update-enabled build receives
  updates, a build with updates switched off never does, whatever it is used for.
- **Release:** a numbered version of the app that the maintainers publish on their own schedule. *Publishing a
  release* is the maintainers' act that marks that version. *The release's update* is the one update published
  from it afterwards, once the publishing step has run, and after its tests pass if the test gate of FR-001 is
  confirmed. A phone can receive a change only after the release's update is published; merging a change
  publishes nothing.
- **Update:** the app's own code and assets as of a release, published for builds of one compatible kind.
- **Compatibility:** whether an update can run on a given build; an update made after a change that needs a new
  install is compatible only with builds made after that change.
- **Check threshold:** how long the app must stay in the background before its return triggers a check. It is
  open whether there is one at all; with none, every return to the foreground triggers a check. *Proposed by
  Sage, awaiting LNSD's acceptance:* 15 minutes.
- **Reload threshold:** how long the app must stay in the background before a downloaded update is switched to.
  *Proposed by Sage, awaiting LNSD's acceptance:* no reload threshold, because the switch happens when the app
  leaves the foreground (FR-008); this entry would then be removed.

## Success Criteria

- **SC-001:** A change that needs no new install, in a published release, is running on a phone that had a
  compatible update-enabled build installed before the release was published, after at most two starts of the app
  counted from the publish of the release's update, where the first start begins after that publish, has a
  connection and keeps the app in the foreground for at least 60 seconds, with no cable and no reinstall
  [NEEDS CLARIFICATION: the 60 seconds is a proposed precondition; is it accepted? Proposed by Sage, awaiting LNSD's
  acceptance: see Open Questions].
- **SC-002:** With the app left open when a release with a visible change is published and its update has been
  published, a stay in the background longer than the check threshold and a return, followed by a stay longer than
  the reload threshold and a return, shows the change, with no restart by the user [NEEDS CLARIFICATION: this
  depends on what starts the switch while the app is out of sight, which is open; the one documented route runs at
  most every 15 minutes, at a time the system picks. Proposed by Sage, awaiting LNSD's acceptance: see Open
  Questions].
- **SC-003:** In every run of the test and measurement journeys on a build with updates switched off, the build
  shows the code it was built from, including when an update has been published for the same source.
- **SC-004:** With the network off, every journey that passes on a build with updates switched off passes on an
  update-enabled build of the same source [NEEDS CLARIFICATION: this runs journeys on an update-enabled build, which
  the FR-012 open question decides whether to allow. Proposed by Sage, awaiting LNSD's acceptance: see Open
  Questions].
- **SC-005:** Across a switch to an update, no input, as NFR-002 defines it, is lost.
- **SC-006:** No screen, prompt or message about updates is shown in any journey, including when the update
  service cannot be reached, apart from the upgrade notice of FR-016 when a release needs a new install.
- **SC-007:** In sessions as short as a typical use of the app, a published update is running after at most
  [NEEDS CLARIFICATION: how many starts, and how long is a typical session? Proposed by Sage, awaiting LNSD's
  acceptance: see Open Questions] starts of the app counted from the publish of the release's update.

## Assumptions

- Most changes touch only the app's own code and assets, so most changes can reach the phone as updates.
- The number of phones using the app stays within the free tier of the update service.
- The user accepts that an update arrives two starts, or two returns from the background, after the release's
  update is published, not at the moment the change is merged.
- Releases are published often enough that waiting for the next one is acceptable to the user; how often is open
  (FR-001).

## Open Questions

- **FR-001:** Is the test gate before publishing confirmed? It refines the decision to publish with each release.
  How often are releases published? The schedule is the owner's and is not set here.
  - *Proposed by Sage, awaiting LNSD's acceptance:* confirm the test gate, and add after "its tests pass": "A
    release whose tests fail publishes no update." The cadence is not a requirement and stays in Assumptions.
- **FR-002:** Once the app applies updates in the background, does its own check, run after the first screen
  shows, replace the update mechanism's automatic check at launch? It is a refinement of the decision to keep the
  library default first and add the check on return to the foreground, and awaits the owner.
- **FR-007:** Is there a check threshold at all, or does every return to the foreground check? If there is one,
  how long must the app stay in the background before its return triggers a check? Both refine the decision to
  check on return to the foreground. Is skipping
  the check while a downloaded update waits confirmed? If it is, a user whose input never saves stays on the
  waiting update and receives no newer one.
  - *Proposed by Sage, awaiting LNSD's acceptance:* "WHEN the app returns to the foreground after 15 minutes or more
    in the background, and no downloaded update is waiting, THE SYSTEM SHALL check for an update." No public source
    sets the 15 minutes; it is Sage's judgement that a return within it is the same sitting.
- **FR-008:** How long must the app stay in the background before a downloaded update is switched to, and may a
  brief switch to another app trigger it at all? What starts the switch while the app is out of sight is open too,
  and decides which thresholds can be met.
  - *Proposed by Sage, awaiting LNSD's acceptance:* "WHEN an update has been downloaded and the app leaves the
    foreground, THE SYSTEM SHALL switch to the update before the user next sees the app, unless FR-009 applies or
    the app itself sent the user to another app." It needs no background timer, since leaving the foreground is a
    moment the app can act on. Its cost is that a brief trip to another app also triggers the switch, once per
    release. Whether the switch works there is for the first device check to prove; if it does not, the update runs
    at the next start (FR-003).
- **FR-009:** Follows FR-008.
  - *Proposed by Sage, awaiting LNSD's acceptance:* replace "next stay in the background longer than the reload
    threshold" with "next time the app leaves the foreground".
- **FR-010:** Does the free tier of the update service allow directing builds back to the version built into
  them, and republishing an earlier update?
- **FR-012:** Are builds for development, tests and measurements built with updates off by default rather than
  always, so that SC-004 and NFR-001 can run on an update-enabled build with no update loaded? It refines the
  decision that a build used for tests or measurements never loads a remote update, and awaits the owner. A
  further proposal, also awaiting the owner: a comparison run may use an update-enabled build that asks for
  updates from a line nothing is ever published to, provided the run records that the build launched the code
  it was built with.
  - *Proposed by Sage, awaiting LNSD's acceptance:* accept off by default rather than always, and the comparison run
    on a line nothing is ever published to; both would move from here into FR-012's text.
- **FR-015:** After a switch in the background, does the user return to the screen they left, or is landing on
  the first screen an accepted cost? The goal that updates are invisible when they work holds only for the first
  answer.
  - *Proposed by Sage, awaiting LNSD's acceptance:* "… THE SYSTEM SHALL show the screen the user left, with the
    input the app had saved. Scroll position and open menus are not kept." A switch on leaving the foreground makes
    returning to the first screen a visible loss.
- **FR-016:** The owner asked for an upgrade notice; is it accepted? What does it say, where does it appear, and
  can the user dismiss it? It changes the scope set by FR-013, SC-006 and the Non-Goals, which exclude any other
  message about updates.
  - *Proposed notice text, awaiting the owner:* "A new version of selectrica needs to be installed. This one keeps
    working, but it no longer gets updates." with one action, "Get the new version". It is a proposal, not the
    requirement's wording.
  - *Open: where the action leads.* Today a build reaches the phone only by cable, and distributing builds is out
    of scope. Android also accepts a new build over the installed one only when both are signed with the same
    key, so a build the user can download needs a stable signing key, and release signing is out of scope too.
  - *Proposed by Sage, awaiting LNSD's acceptance:* accept the notice as the owner's request, with this text: "WHEN
    a published release needs a new install that the installed build does not have, THE SYSTEM SHALL show on the
    first screen a notice that a new version needs to be installed and that this one no longer gets updates, with
    one action that opens the release's page. The notice SHALL NOT block the app, and the user can dismiss it until
    the next start." A button that installs the build would need build distribution and release signing, left to a
    separate requirement.
- **NFR-001:** Is the proposed limit of 100 ms, measured as the median of at least 10 cold launches with the
  network on and off, accepted?
  - *Proposed by Sage, awaiting LNSD's acceptance:* keep the 100 ms and the text as it is.
- **US-4:** Should the app check and download while it is in the background, so that one stay brings the change
  instead of two? It is an option, not a decision.
- **SC-001:** Is 60 seconds in the foreground accepted as the first start's precondition?
  - *Proposed by Sage, awaiting LNSD's acceptance:* accept the 60 seconds as a test precondition.
- **SC-002:** Can it be met at all? It depends on what starts the switch while the app is out of sight (FR-008).
  - *Proposed by Sage, awaiting LNSD's acceptance:* "With the app left open when a release's update is published: 15
    minutes or more in the background and a return, then, once the update has downloaded, leaving the foreground and
    returning shows the change, with no restart by the user." It follows the FR-007 and FR-008 proposals.
- **SC-004:** Can it run at all? It depends on the FR-012 open question.
  - *Proposed by Sage, awaiting LNSD's acceptance:* allow it, by the FR-012 proposal.
- **SC-007:** How long is a typical session, and how many starts may an update take to arrive in such sessions?

  - *Proposed by Sage, awaiting LNSD's acceptance:* "In sessions of 10 seconds each on a mobile connection, a
    release's update is running after at most three starts counted from its publish." Both figures are Sage's
    estimate, not a measurement; the first measurements confirm or correct them.
## References

- [AGENTS.md](../../AGENTS.md#the-goal-the-experience-on-a-phone) - Source: The experience on a phone that every
  requirement here is judged by
- [Sign your app](https://developer.android.com/studio/publish/app-signing) - Source: Android accepts an update
  only from a build signed with the installed app's key
- [Response Time Limits](https://www.nngroup.com/articles/response-times-3-important-limits/) - Source: The
  100 ms limit proposed for NFR-001
