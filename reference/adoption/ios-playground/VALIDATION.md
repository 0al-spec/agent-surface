# Validation

## Task-specific consent and owner recovery

On 2026-12-26, Xcode 27.1 ran the checks below on the iPhone Air simulator
with iOS 27.0. The local result bundles are under `evidence/consent-1798315440631`
on the project's TB5 volume.

- `model.xcresult` passed all 37 model/core tests. The checks cover exact
  photo IDs at issuance and execution, empty selection, persisted exclusions,
  partial restore, stale previews and undo across relaunch and revocation.
  Model and UI runs were separated after a simulator launch failure.
- `journeys.xcresult` passed eight UI scenarios. Inspected the light and dark
  cards, expanded permissions and the selection changing from 24 to 23.
  The new journeys undo album additions and restore a batch after revocation.
- `additional.xcresult` passed five more scenarios, including native Live
  Activity pause, resume and deep linking. The Dock test encountered a
  previous task on launch. After isolating its initial state, the same
  assertions passed in `dock-recheck.xcresult`. All 14 distinct UI scenarios
  passed across these runs. Long presses still produce the existing UIKit
  context menu warning about `_UIGravityWellEffectAnchorView`.
- `scripts/verify-evidence.py` with `--verify-registration-signature` verified
  the local registration signature and five receipts in a sample export.
  This check establishes neither external trust nor full ASP conformance.
- The signed Debug device build passed `codesign --verify --deep --strict`.
  The existing iPad orientation warning remains. No physical phone was
  available for this run.

## Home Dock and Agent Access controls

On 2026-12-26, Xcode 27.1 ran the following checks on the iPhone Air simulator
with iOS 27.0. Screenshots and test results are stored on the project’s TB5 volume.

- `dock-radius.xcresult` passed 32 model/core tests and five UI scenarios.
  Inspected the compact home layout in light and dark appearances. Skydive
  occupies the rightmost 68 pt square in the Dock. The tests open chat from
  that button and local Search, resume processing through the context menu,
  and open Agent Access from an existing Grant.
- `agent-progress-photos.xcresult` passed four UI scenarios after the control
  moved up to the progress row. Pause and Resume share a hit target above the
  Live Activity row. Their frames match, and the counter advances after
  resuming. A missing view permission offers Review Access instead. The
  approval, recovery, Skydive chat and native Live Activity paths passed.
- `access-controls-final.xcresult` passed both follow-up scenarios.
  A cold launch preserved the same Grant with Resume visible. After
  completion the progress row had no pause or resume action.

Earlier checks exposed an oversized accessibility frame for the Dock button
and a wrapping action label in the progress row. Separate accessibility
containers and explicit button content fixed them. Two combined test runs
stalled before starting tests and were interrupted. The results above are
from completed runs.

One restoration run did not reach Organize after tapping the Photos
accessory. The test result contained no screenshot for that failure.
The restoration test now uses the Dock’s Agent Access shortcut. The direct
Photos entry passed in the approval and view-access scenarios. The simulator
reports a UIKit warning about `_UIGravityWellEffectAnchorView` during a long
press on the SwiftUI context menu. The menu appeared and its actions worked.

The signed build in `progress-inline-device.log` passed deep signature
verification and retained the existing iPad orientation warning. CoreDevice
confirmed installation on the physical iPhone Air. The device was locked
when the initial launch was requested. Visual checks used simulator captures.

## Agent Surface app icon

On 2026-12-26, checked the three SVG layers in Icon Composer. Only the
open ring uses Liquid Glass. Inspected Default and Dark at 1024 px and
at small sizes, plus the Clear and Tinted variants. The Xcode 27.1 device
build names `AgentSurface` as its primary icon and includes the compiled
appearance variants in `Assets.car`.

`icon-springboard.xcresult` passed 32 model/core tests and the two selected
UI scenarios on the iPhone Air simulator running iOS 27.0. The SpringBoard
captures show the blue sphere on the app and the Skydive asterisk in the
Live Activity. Pause, resume, deep linking and the chat handoff to Photos
all passed.

The signed build in `icon-device.log` passed deep signature verification
and retained the existing iPad orientation warning. CoreDevice confirmed
installation and launch on the physical iPhone Air. The running executable
matched that installation. Visual checks used Icon Composer and the simulator.

## Skydive chat and photo organization

On 2026-12-26, Xcode 27.1 ran the tests on the dedicated iPhone Air simulator
with iOS 27.0. The model checks a fresh proposal for today's photos across
albums, with no issued authority or receipts until confirmation. It also
checks the clock at every step. The 24-photo organization takes 48 one-second
ticks, review takes 24, and each produces exactly 24 ASP exchanges. A new
Grant resets partial progress toward the next tick. Expiry is checked even
on a tick with no planned photo action.

`skydive-chat-full.xcresult` passed all 32 model/core tests and 11 UI
scenarios with zero failures or skips. UI checks cover the chat shortcut,
new chat and manual input, refusal without a Grant, preselected Organize,
explicit approval, return to the active task and access from the native Live
Activity. Launching Photos directly still starts a fresh draft with Read Only.
Inspected light and dark captures, the request, the paused conversation
and system activity in `skydive-chat-full-screenshots`.

The signed iOS build in `skydive-chat-air.log` passed deep signature verification
with Egor Merkushev signing. CoreDevice confirmed installation and launch on
the physical iPhone Air. The running process matched the newly installed app
path. The existing iPad orientation warning remains. Visual inspection used
simulator captures. The physical screen was not independently inspected.

## Foreground progress and Photos navigation (earlier Dock)

At this stage the Photos tab-bar accessory and simulated home dock both
displayed the current Skydive task. The Dock now uses the Skydive context
menu described above. The native ActivityKit extension still owns the
system presentations.

On 2026-12-26, Xcode 27.1 ran the model and UI suites on the dedicated iPhone
Air simulator with iOS 27.0. Build products, logs and result bundles are in the
checkout-specific TB5 directory.

- `foreground-photos.xcresult` passed all 29 model and core tests and all
  nine UI scenarios. These included SpringBoard pause, resume and return
  from the system Live Activity, plus the ASP issuance and recovery journeys.
- The foreground checks compare Library title and photo coordinates before
  and after consent, then scroll and compare the grid again at completion.
  They check distinct hit targets for access and pause, resume from the
  simulated home dock and inspect the final result through Agent Access.
- The Photos journey checks the Library and Collections title frames, opens
  Favorites, searches for Forest, opens a matching photo and closes both
  the viewer and search before reopening Photos.

Earlier runs exposed ambiguous UI queries for the covered home screen and
the two Close buttons in search and the photo viewer. The bars now have
distinct identifiers, and the viewer test scopes Close to its navigation bar.
Simulator captures also caught a centered title and a clipped leading label.
The final title uses its intrinsic width and the larger text sizes use the
system title layout. The first full run also showed that the accessory
covered the album labels on initial presentation. The follow-up reduced
vertical spacing, increased the task label contrast and added assertions
for the first visible album and the Videos filter.

`foreground-layout.xcresult` passed all four affected scenarios after these
adjustments. The two appearance runs check that the first album clears the
bar on Air. The other runs cover denied access and Photos navigation,
including filtering the library to videos. Inspected the light and dark Air
simulator captures in `foreground-layout-screenshots` and the SpringBoard
activity captures in `foreground-photos-screenshots`. No full Dynamic Type,
iPad or older OS matrix was run.

`foreground-photos-device.log` records a successful build. Deep signature
verification passed and the app was installed on the physical iPhone Air
with Egor Merkushev signing. The pre-existing iPad orientation warning also
appears in the earlier `square-widgets-device.log`. The first launch request
was denied because the device was locked. Physical-screen appearance was
not independently inspected.

## Square home widgets

Both home widgets use a 1:1 aspect ratio instead of a fixed 156-point height.
`square-widgets.xcresult`: the existing Photos launch/close UI scenario passed.
Inspected `square-widgets-home.png` from the iPhone Air simulator: the calendar
and photo cards are equally sized squares. The signed device build and signature
verification passed; the update was installed and launched on physical Air.
Physical-screen appearance was not independently inspected.

## In-app activity overlay (superseded)

The fallback activity now overlays each foreground screen's content below native
navigation. It is no longer a sibling above the screen in a vertical stack, and
expansion no longer hides Photos' navigation bar. Separate semantic tokens define
the canvas, raised activity surface, outline and shadow; labels and glass controls
adapt to the current appearance.

`activity-overlay-scroll.xcresult`: both new light/dark UI scenarios passed.
They create a real local Grant and wait for normal task completion to reveal the
fallback. Assertions compare photo and Large Title coordinates before appearance
and after expansion (within 1 point), verify grid scrolling and native title
collapse, compare photo coordinates while expanding in the scrolled state, and
check that the toolbar controls remain hittable. Closing Photos also succeeds
with the fallback expanded. Inspected full-screen captures of compact, expanded
and scrolled states in `activity-overlay-screenshots`.

The native Live Activity pause/resume/Access scenario passed in
`activity-overlay.xcresult`. That earlier run's two new overlay scenarios failed
at the scroll assertion: their gesture began in the bottom accessory area. Moving
the test gesture into the photo grid fixed the test; production code was unchanged
between the two runs. The ASP model and native widget implementation are unchanged.

`activity-overlay-device.log`: the signed iOS build and deep code-signature
verification passed. Installed and launched the updated app on the physical
iPhone Air with Egor Merkushev signing. Visual review used simulator captures;
the physical screen, other devices and the accessibility-size matrix were not
independently inspected.

## Executing local ASP — current implementation

Validated on 2026-12-26 with Xcode 27.1 and the dedicated Agent Surface QA
iPhone Air simulator (iOS 27.0). Build products and evidence remain in the
checkout-specific TB5 directory. The previous sections below record earlier
UI-only revisions; their no-protocol statements do not describe this revision.

- `asp-final-tests.xcresult`: **29 model/core tests and 2 UI scenarios passed**,
  zero failures. The core suite includes affirmative one-use consent, failed
  issuance rollback, credential and exact resource admission, independent
  Photos checks, tampered requests/parent receipts, idempotent replay/conflict,
  expired/revoked/generation-fenced authority, one-use approval, P-256 local
  registration verification, atomic effect failure, immutable export bindings,
  fail-closed cold restoration and cancellation by dismissing approval.
  A full ledger still permits owner recovery and revocation.
- The two final UI scenarios exercise Protocol Details / actual scope denial /
  receipt inspection / the same Grant after process restart, and the complete
  grant / work / approval / revoke / recovery journey. The latter also checks
  progress after Resume and the aligned permission controls.
- `asp-signed-tests.xcresult`: the other **5 UI scenarios passed** before the
  final fixes: card continuity and scope cancellation, dark appearance,
  denied-view access review, native Live Activity pause/resume/Access, and
  independent Photos launch/close. That run also contained the two UI failures
  fixed and rerun above; it is not a wholly passing result bundle. The fixes
  keep the scope probe's result inline in the inspector and summarize routine
  progress in Recent Activity so batch actions stay reachable. Activity Log
  retains the complete history.
- Actual screenshots in `asp-final-screenshots` were inspected for the
  inspector, inline denial and receipt details. System-rendered native Live
  Activity captures from the passing native scenario retain the status-icon
  inset. UI evidence is from the simulator, not the physical phone.
- `python3 scripts/verify-evidence.py fixtures/local-execution.json
  --verify-registration-signature` passed: 5 receipts, 2 successful actions,
  1 blocked request, and the local registration signature verified with its
  exported public key. The fixture is emitted by the Swift execution tests.
  Separate mutations of the Grant, parent, output, secret-field projection and
  a rehashed but mismatched output selection were all rejected.
- `asp-device.log`: the signed generic iOS build passed with the Egor Merkushev
  team. Deep code-signature verification passed, including the embedded
  extension; the host has its own private Keychain access group. Installation
  of this revision on the physical Air succeeded after it reconnected.
  Launch was rejected because the phone was locked. This revision has not
  been visually inspected on the physical screen.

The initial simulator command disabled signing and could not access Keychain
(`-34018`). The final commands use ad-hoc signing and the app's own private
Keychain entitlement; no insecure persistence fallback was added. Early failed
runs and Xcode's stalled diagnostic collection are not counted as passing
checks. `-collect-test-diagnostics never` avoids sysdiagnose collection while
retaining assertions, logs and screenshot attachments. The device build retains
the pre-existing iPad orientation warning. Xcode also logs its SDK build-string
parsing warning during tests; the final test runner reports success.

The executed behavior is a local, same-process ASP slice over bundled sample
photos. Grant and action checks are real, but there is no external agent,
PhotoKit access, remote issuer, OAuth/DPoP transport, arbitrary-code sandbox,
receipt-signing profile or full conformance claim. Exported unsigned hashes do
not authenticate a producer. See [LOCAL-ASP.md](LOCAL-ASP.md) for exact contracts
and the pinned normative source baseline.

## Earlier UI-only baseline

Validated on 2026-12-26 with Xcode 27.1 (27A9275), using an iPhone Air
simulator running iOS 27.0. Deployment target is iOS 26. All build products,
intermediates and test result bundles were routed to an isolated TB5 checkout
directory, including explicit SYMROOT and OBJROOT overrides.

## Executed checks

- `xcodebuild ... CODE_SIGNING_ALLOWED=NO build`: passed.
- `xcodebuild ... -only-testing:AgentSurfacePlaygroundTests test`: 8 Swift
  Testing tests passed, covering scope composition, draft isolation,
  pause/revoke, denied removal, exact-once move to Recently Deleted, expiry,
  reset and lossless recovery after revocation.
- `xcodebuild ... -only-testing:AgentSurfacePlaygroundUITests
  -parallel-testing-enabled NO test`: 2 UI tests passed, zero failures.
- The UI journey opens Photos from the demo home, chooses Organize, changes
  the date scope and checks its count, applies the grant, pauses/resumes work,
  moves the 12 selected duplicates to Recently Deleted, checks the resulting
  library count and receipt, revokes access, restores all photos and checks
  Activity Log. The five segmented controls are checked for equal width
  and an aligned trailing edge.
- A separate UI test selects dark appearance and opens the Grant sheet.
  Full-screen screenshots are captured as XCTest attachments, including the
  compact Grant card, permissions, recovery and Activity Log.

Visual review found a home-screen wallpaper/safe-area issue, a verbose scope
footer and toolbar edges behind the expanded activity capsule. The wallpaper
was moved into a background, the footer shortened, and the Photos navigation
bar hidden while the capsule is expanded. UI checks were repeated after fixes.

## Evidence and limits

Local evidence includes build/test logs, result bundles and exported screenshots.
The refinement unit checks passed in `refinement.log`; the initial UI run
failed and Xcode diagnostic collection was stopped after hanging. The dark
appearance test passed in `refinement-ui.xcresult`. The recovery journey is
recorded separately in `recovery-verified.xcresult`. Tests wait for hittability
and scroll rows clear of the pinned footer before tapping. These generated artifacts are not checked into Git.
Xcode's MCP integration required separate project approval, so interaction
verification used command-line XCUITest instead.

This verifies the sample's in-memory state model and simulator interaction.
The refined build was installed and launched on the physical iPhone Air
(iOS 27.3.1), signed by Egor Merkushev, using `devicectl`. Visual review was
performed on simulator screenshots; physical-device appearance, iPad layout,
the complete accessibility matrix and older supported OS versions were not tested. No ASP protocol, external
authorization, cryptographic receipt or sandbox enforcement was exercised.
The activity capsule is an in-app simulation, not an ActivityKit extension.


## Resume follow-up

`resume.xcresult`: 9 model tests and 3 UI tests passed. The UI journey now
asserts that the progress value advances after Resume. A separate scenario
sets View Photos to Deny, verifies “View access required” and Review Access
instead of an ineffective Resume, then opens the access editor. The model
covers both Deny and Ask without silently elevating either permission.
Progress interpolation respects Reduce Motion. The signed build was refreshed
on the physical Air; screen inspection remains simulator-based.


## Persistent card shell

`card-shell.xcresult`: all 4 UI tests passed after replacing the Grant flow's
navigation stack with a persistent shell and opacity transitions. A new test
checks that the primary button retains its width and bottom position through
overview/permissions/back, that the selected preset survives return, and that
Back from Photo Scope discards unapplied filters. The existing full journey,
dark appearance and blocked-view-access scenarios also passed.

A simulator recording was inspected around the forward and return transitions:
the shell resizes without a horizontal push, and the shared footer stays visible.
The local `card-transition.mp4` excerpt shows these interactions at normal speed.
The state-model implementation is unchanged from the 9-test Resume follow-up.

## Standalone app presentations

`photos-final.xcresult`: all 5 UI tests passed on an iPhone Air simulator
running iOS 27.0. Photos and Settings now have separate full-screen
presentations. Photos uses a native Large Title and a trailing close button;
the home screen no longer shares or scales a navigation stack. Its wallpaper
fills the outer container, and its three app icons align with the leading edge
of the widgets.

The new scenario verifies the large native title, absence of a root Back button,
tab switching, close/reopen and launching the Grant directly from Skydive.
The full journey also closes Photos with an active grant, checks activity on the
home screen, reopens Photos and verifies that Resume advances progress. Session
sheets belong to the foreground presentation. The activity capsule has its own
layout space above navigation, avoiding overlap with the navigation bar.

Final screenshots and a simulator recording were captured. Earlier shared-simulator
runs were interrupted by other apps; a separate simulator also required restart
after a runtime data-migration failure. The successful final run used the separate
Agent Surface QA device. Those interrupted runs are not counted as passing checks.
The model code remains unchanged; its 9-test result is recorded above.

`photos-final-device.log`: signed physical-device build passed with the Egor
Merkushev team. Installation on the physical Air succeeded. The launch request
was rejected because the device was locked; this revision has not been visually
verified on the physical screen.

## Native Live Activities

Added an embedded ActivityKit/WidgetKit extension with compact, minimal,
expanded and Lock Screen presentations. LiveActivityIntent pause/resume uses
the app process and the saved demo session. Commands are idempotent and bound
to one grant. Background execution is finite; expiration pauses work. No APNs,
App Group, real photo access or normative ASP behavior was added.

- `live-final.xcresult`: all 13 model tests and 6 UI scenarios passed on the
  dedicated Agent Surface QA iPhone Air simulator (iOS 27.0).
- The native UI scenario opens the system Lock Screen presentation, expands
  Dynamic Island from SpringBoard, resumes and pauses without foregrounding
  the app, follows Access to the existing Grant and revokes it.
- `live-polished.xcresult`: the native scenario passed again after compacting
  the layout and removing redundant “Agent paused” text. Pause remains
  identifiable by its icon, Resume action and accessibility label.
- Inspected the actual system-rendered screenshots, including
  `31-native-expanded-paused.png` and `34-native-lock-screen.png` in
  `live-polished-screenshots`. Controls fit without clipping.
- Read the official Impeccable `distill`, `craft-floor` and `polish` playbooks
  directly from `pbakaus/impeccable`; the local Impeccable launcher is not
  installed. Refinement retained the native system presentation.
- The generated Xcode project and `project.yml` include the same extension,
  shared attributes/intent sources and embedding dependency. Verified
  `NSSupportsLiveActivities = true` in the built host and the WidgetKit
  extension point in the embedded `.appex`.
- `git diff --check` passed. Simulator visual evidence does not establish
  appearance on the physical phone, iPad, older OS versions or CarPlay.

`live-device.log`: the final signed device build passed with the Egor Merkushev
team. Deep code-signature verification passed for the app and embedded extension.
Installation and launch both succeeded on the physical iPhone Air. The native
system interactions above were visually verified on the simulator, not on the
physical screen. The build retains the pre-existing iPad interface-orientation
warning; this change does not alter supported orientations.

## Grant card dismissal controls

Removed the top close/back buttons and their reserved space. The native drag
indicator remains visible. Every Grant step uses **Don't Allow** to dismiss;
**Back** lives in the footer and preserves the existing scope-cancellation
behavior. The card detents are slightly shorter to fit the reduced header.

`grant-controls.xcresult`: all 4 affected UI scenarios passed on Agent Surface
QA: card continuity and cancellation, dark appearance, the complete grant /
approval / revoke / recovery journey, and independent Photos launch/close.
The card scenario also verifies refusal on both overview and permissions,
downward swipe dismissal without granting access, and Back below the primary
action. Inspected light and dark screenshots in `grant-controls-screenshots`.
The state model and native Live Activity implementation are unchanged.

`grant-controls-device.log`: signed device build passed, and installation on
the physical Air succeeded. iOS rejected launch because the phone was locked;
this revision was not visually inspected on the physical screen.

## Expanded Live Activity status icon

Reserved a 32 × 28 point slot with an additional trailing inset for the
expanded Dynamic Island status glyph. This keeps the symbol clear of the
region's curved clipping boundary. Compact, minimal and Lock Screen layout
are unchanged.

`live-icon-inset.xcresult`: the native Pause/Resume/Access scenario passed.
Inspected system-rendered paused and running screenshots in
`live-icon-inset-screenshots`: both status glyphs are complete, and the
progress and lower controls remain fully visible on the iPhone Air simulator.

`live-icon-inset-device.log`: signed device build passed. Installation and
launch both succeeded on the physical iPhone Air with Egor Merkushev signing.
Physical-screen appearance has not been independently verified.
