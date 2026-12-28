# Agent Surface Playground

A native SwiftUI iPhone demo of what application-specific agent delegation
could feel like. A simulated home screen opens Skydive chat or Photos. In
Photos a user chooses Skydive's permissions, scope and duration, watches
its activity, approves a specific move to Recently Deleted, revokes access
and restores photos.

The bundled Photos library and scripted Skydive agent now use an **executing
local ASP slice**: consent-bound issuance, a runtime-held credential,
application-side authorization and linked runtime/application receipts. It is
an informative example of selected contracts, not a full ASP conformance or
remote-agent isolation claim. [LOCAL-ASP.md](LOCAL-ASP.md) pins the source
baseline, defines the local extensions and states the limits.

Live Activities use a real ActivityKit / WidgetKit extension with Dynamic Island
and Lock Screen presentations. The app does not request photo-library access,
invoke a model or make network requests. Authority, effects and receipts are
saved atomically in an AES-GCM sealed local store with a device-only Keychain
key. The ordinary UserDefaults snapshot is presentation state, never authority.
An old UI-only Grant requires fresh consent after updating.

## Open and run

Open `AgentSurfacePlayground.xcodeproj`, select the `AgentSurfacePlayground`
scheme and an iPhone simulator, then Run. Requires Xcode with the iOS 26 SDK or
newer. Skydive, Photos and Settings open in full-screen presentations with
their own navigation stacks and close buttons in the trailing toolbar.
Closing Photos returns to the screen that opened it. Agent access and task
progress are shared across presentations.

The Grant uses a single material card. The proposed action, selection,
duration and local processing disclosure appear before consent. The card
expands for details and contracts on return without a navigation push.
Back discards unapplied filters and exclusions. Apply Scope updates only
the draft. Reduce Motion disables the explicit
transition animation. Segmented controls share a fixed trailing column, with stacked
rows at accessibility text sizes. The app uses SwiftUI's system sheets, navigation, segmented pickers,
Liquid Glass buttons and a native tab-bar accessory. There are no dependencies.

For a physical iPhone, choose your signing team in Xcode. The project does not
contain a development-team identifier or a provisioning profile.

The checked-in Xcode project is generated from `project.yml`. After changing
project configuration, regenerate it with XcodeGen:

```sh
xcodegen generate
```

For command-line builds, choose an explicit derived-data location. If global
Xcode preferences override product/intermediate locations, pass matching
`SYMROOT` and `OBJROOT` overrides too:

```sh
xcodebuild -project AgentSurfacePlayground.xcodeproj \
  -scheme AgentSurfacePlayground \
  -destination 'platform=iOS Simulator,name=YOUR_SIMULATOR' \
  -derivedDataPath /path/to/build/DerivedData \
  SYMROOT=/path/to/build/DerivedData/Build/Products \
  OBJROOT=/path/to/build/DerivedData/Build/Intermediates.noindex \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build
```

Simulator builds need ad-hoc signing and the app's private Keychain entitlement;
`CODE_SIGNING_ALLOWED=NO` produces an app that cannot open its authority store.
No development account is needed for simulator ad-hoc signing. Device signing
still uses the team selected by the developer.

Use the same routing with `test` to run the Swift Testing and XCUITest suites.
`-collect-test-diagnostics never` avoids slow simulator sysdiagnose collection;
assertions, logs, screenshots and result bundles remain enabled. On the project
owner's Mac, follow the global TB5 build/cache instructions before running a
build; the example paths above are placeholders, not permission to bypass them.

## Language

The demo and its Live Activity support English and Russian. Set the app
language in iOS Settings, or choose the App Language in the Xcode scheme’s
Run options. English is the development language. The instructions below
use the English labels.

Both targets use `Shared/Localizable.xcstrings`. The UI translates sample
names, permission summaries and activity entries. Changing the language
keeps the existing grant and its photo IDs. Protocol JSON, identifiers,
hashes and the exported evidence stay in their original form.

## Start from Skydive

1. Tap the black **Skydive** icon at the right end of the Dock. The chat starts
   with a request to organize today's photos. To replay it, tap the
   new-chat button, then choose the suggestion or type a photo request.
   Replies are scripted locally. The transcript lasts until you close the
   chat or start a new one.
2. Tap **Set Up Access in Photos** in the reply. Photos proposes **Organize**
   for photos taken today across all albums. Tap **Allow 24 Photos** to
   authorize the task immediately. To narrow access first, tap **Today**,
   uncheck the **Mortgage statement** in the first row and tap **Apply Scope**.
   Confirm **Allow 23 Photos**. The statement stays in your library. To check
   the exclusion, open **Agent Access → Protocol Details → Check Photo Scope**.
   The count reflects the current sample library. Declining leaves Photos open
   without issuing a Grant. The chat itself cannot issue one.
3. Close Photos to see the same task in the conversation. With an existing
   Grant, **Open in Photos** opens Agent Access, including when the current
   permissions are insufficient. Changes require a new confirmation in Photos.

The simulated home screen keeps Photos and Settings below the two widgets.
**Search** finds Photos, Settings and Skydive locally. The Phone, Safari and
Messages icons are decorative. Touch and hold Skydive for **Agent Access**.
When a task can be paused or resumed, the same menu offers that action.

Close Photos and Skydive during a task to see the simulated Dynamic Island
on the demo home screen. Tap or hold the capsule to expand it. **Pause** and
**Resume** control the current task. **Access** opens its Grant in Photos.
Tap the header or outside the panel, or swipe up to collapse it.

The sample agent adds photos to **Skydive Picks**. It processes one authorized
photo every two seconds when organizing, or one per second when reviewing.
The default 24 photos take about 48 or 24 seconds respectively, excluding
pauses. The clock checks expiry every second. Background time is finite.

## Start from Photos

1. Tap **Photos** on the simulated home screen. Filter **Library**, explore
   **Memories**, **Pinned** and **Albums** in **Collections**, or tap the
   magnifier to search the bundled photos by title or album. Use **×**
   in the top toolbar to return home.
2. Tap **Let Skydive help with Photos** above the tab bar.
3. Photos starts with **Read Only** for a new request. Open **Permissions →
   Preset** and tap **Organize** to return directly to Permissions.
   Review or edit the rules, then tap **Done** to return to the proposal.
   Organize allows viewing and adding
   photos to Skydive Picks, denies edits and sharing, and asks before Trash.
4. Tap the thumbnails to open **Photo Scope**. Filter by album, date, media
   type or favorites, then uncheck individual items. Select All and Deselect All
   affect only visible matches. **Apply Scope** returns to the proposal.
   Choose a duration and confirm the count. **Don't Allow** or a downward
   swipe dismisses the card without granting access.
5. Watch the task and photo count above the Photos tabs. Tap the progress ring
   to pause or resume, or tap **Skydive** to open **Agent Access**. Use **Pause**
   or **Resume** beside the progress bar in the top card. If Skydive lacks
   permission to view photos, use **Review Access** there. **Recent activity**
   counts distinct photos viewed or organized under each Grant as work proceeds.
   Tap the count to inspect individual receipts. Pauses, denials and moves
   to Recently Deleted appear separately. From the simulated
   home screen, touch and hold Skydive in the Dock. Leave the playground
   or lock the phone to see the native Live Activity. Touch and hold the
   Dynamic Island to expand it. Tap **Access** to return to the same Grant.
6. In **Agent Access**, choose **Review Duplicates**. Review the exact selected
   photos, then approve or decline. Approval moves only those demo items to Recently Deleted;
   the activity history records the result. Read Only denies this action.
7. Tap **Edit Access** below **Protocol Details** in the **Access** section to
   change the current Grant. **Revoke Access** at the bottom stops further work
   and invalidates pending approval. Completed effects remain in the sample library.
8. Open **Activity Log** in Photos options. Under **Changes you can undo**,
   review a group of additions to **Skydive Picks** or a move to **Recently
   Deleted**. Use **Undo Addition** or **Restore Photos**, even after revocation.
   The owner action appears above the original receipts in History. You can
   also restore individual photos in **Recently Deleted**. Reset Demo clears
   the saved demonstration.
9. Open **Agent Access → Protocol Details** to inspect the actual Grant and
   Surface JSON. **Check Photo Scope** attempts an out-of-scope read through the
   same runtime path and records its denial. **Export Evidence** saves public
   documents and receipts without credentials. Open a journal entry to inspect
   both receipts, the exact request/result and their verified hash bindings.
10. **Collections → Skydive Picks** shows the album actually populated by
    authorized Organize calls. Relaunch restores the sealed library, Grant and
    evidence, pauses work and invalidates pending approvals. Resume uses a new
    session generation.
11. In **Settings**, choose **Light**, **Dark** or **System**. The change takes
    effect immediately and persists across launches. **Reset Demo** at the bottom
    asks for confirmation before restoring the samples and clearing access and
    activity. Your appearance choice stays in place.

The initial library has 36 items, of which 24 match Vacation + Today + Photos.
Twelve of those are explicitly marked sample duplicates. The third thumbnail
is a fictional mortgage statement. It uses an existing sample ID so saved demo
libraries also show it. Dates are fixture metadata relative to the demo scenario,
not EXIF values. Grant deadlines use the actual clock. Session and 1 Hour grants
have a one-hour upper bound; Today ends at local midnight, within 24 hours.
Revocation, replacement or reset can end access sooner. A running task restored
after process termination is paused rather than claiming work happened while
the process was absent.

## Native Live Activity

The shared attributes contain only a grant identifier and small display state.
The extension renders compact, minimal, expanded and Lock Screen presentations.
It does not read the photo library or a shared container. `LiveActivityIntent`
runs in the app process, where it restores the saved demo and applies an
idempotent pause/resume command bound to the current grant identifier. Expired,
revoked and replaced grants cannot be resumed by an old system button.

Updates follow actual demo progress. Completion ends the activity and leaves a
short result on the Lock Screen; revocation, expiry and reset dismiss it.
If the user dismisses an activity, the app does not continually recreate it;
Agent Access offers **Show Live Activity** to retry. Disabled system permission
and request failures leave the in-app controls usable.

The simulated home screen, Photos tab-bar accessory and Skydive’s Dock menu
read the same task state as the native Live Activity, independent of ActivityKit
availability. When view access is missing, the simulated Island offers
**Review Access** and hides **Resume**. It disappears on completion, revocation,
expiry or reset. Photos keeps the final count and **Agent Access** still
shows the Grant. Outside the playground, iOS displays the native Live Activity.

The short local task requests finite iOS background execution time. If iOS ends
that time, the task pauses and the last saved progress is preserved. A stale
activity asks the user to open Photos instead of presenting old data as current.
This is not an always-running background agent or an APNs-backed service.

Implementation follows Apple's [ActivityKit lifecycle](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
and [interactive Live Activities](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities)
APIs. No App Group, push notification entitlement or server is required for this
local workflow. Sign both the app and extension with the same development team.

## Verification boundary

The model/core tests cover fresh one-use consent, local identity signatures,
credential/Grant/session/resource authorization, exact approval, idempotency,
atomic effect persistence, canonical hashes, linked receipt verification and
fail-closed restoration. UI scenarios exercise the complete consent / work /
approval / revoke / recovery journey, native Live Activities, the protocol
inspector, a real scope denial and preservation of the same Grant on relaunch.
They also check foreground progress, pause and resume across the Photos tabs
and the Skydive menu, home-screen layout and search, stable grid positions,
collection navigation and photo search.
The independent Python checker also verifies a Swift-generated export.

These checks exercise the selected local contracts. They do not establish
cross-process isolation, producer authentication for unsigned exported receipts,
network interoperability or complete ASP conformance.

Visual/device validation is recorded separately in [VALIDATION.md](VALIDATION.md).
This sample does not change any normative ASP module, registry or conformance claim.

## Assets

See [ASSETS.md](ASSETS.md) for bundled photography sources and licensing.
All UI is rendered with SwiftUI; screenshots of the original concepts are not
embedded as interface elements. The agent mark is a neutral SF Symbol, not a
claim of an official OpenAI application identity.

## Inspect exported evidence independently

```sh
python3 scripts/verify-evidence.py fixtures/local-execution.json \
  --verify-registration-signature
```

The Python verifier recomputes the selected ASP hashes and links independently
of Swift; the optional signature check uses OpenSSL against the exported local
registration public key. This verifies consistency and the registration's
signature, not trust in that key, portable receipt authentication, live
authority or conformance. The fixture was emitted by the Swift execution tests.
