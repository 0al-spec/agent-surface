# Agent Surface Playground

A native SwiftUI iPhone demo of what application-specific agent delegation
could feel like. A simulated home screen opens Photos, where a user chooses
Skydive's permissions, scope and duration, watches its activity, approves a
specific move to Recently Deleted, revokes access and restores photos.

This is an **informative UI concept**, not an ASP implementation or conformance
subject. Photos, Skydive, identity badges, activity receipts and the expandable
island are simulated inside one application. There is no Apple/OpenAI integration,
real Dynamic Island extension, model invocation, credential handling or security
enforcement. The application does not request photo-library access or make
network requests. Its sample library is bundled and all mutable state is in memory.

## Open and run

Open `AgentSurfacePlayground.xcodeproj`, select the `AgentSurfacePlayground`
scheme and an iPhone simulator, then Run. Requires Xcode with the iOS 26 SDK or
newer. Photos and Settings open in full-screen presentations with their own navigation
stacks, native Large Titles and close buttons in the trailing toolbar. Closing returns
to the home screen without scaling the wallpaper. Agent access and progress
are shared across both presentations.

The Grant uses one persistent material card: its passport, close/back controls
and footer stay in a shared shell while the central content crossfades between
overview, permissions and scope. The card expands for detail and contracts on
return, without a navigation push. Back from scope discards unapplied filters;
Apply Scope commits them to the grant draft. Reduce Motion disables the explicit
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
  CODE_SIGNING_ALLOWED=NO build
```

Use the same routing with `test` to run the Swift Testing and XCUITest suites. On the project
owner's Mac, follow the global TB5 build/cache instructions before running a
build; the example paths above are placeholders, not permission to bypass them.

## Try the complete journey

1. Tap **Photos** on the simulated home screen. Open individual photos or
   switch to Collections to explore the bundled library. Use **×** to return home.
2. Tap **Let Skydive help with Photos** above the tab bar.
3. Select **Organize**, choose a duration, and Continue. This preset allows
   viewing and album organization, denies editing/sharing, and asks before moving photos to Trash.
4. Open **Photo Scope**. Combine an album, date and media type; optionally add
   Favorites. The matching count and thumbnails update. Apply Scope, then
   **Allow Access**. Cancel/back leaves uncommitted settings unchanged.
5. Tap the black activity capsule to expand it. Pause/resume the progress or
   open Access. The capsule remains available when returning to the demo home.
6. In **Agent Access**, choose **Review Duplicates**. Review the exact selected
   photos, then approve or decline. Approval moves only those demo items to Recently Deleted;
   the activity history records the result. Read Only denies this action.
7. Use **Edit Access** or **Revoke Access**. Revocation stops further work and
   invalidates pending approval. Completed effects remain in the sample library.
8. Open **Recently Deleted** from Photos options or Collections. Restore one
   photo or all photos, including after revocation. Open **Activity Log** to
   review the move, revocation and recovery. The agent has no permanent-delete
   operation; resetting/relaunching clears this in-memory demonstration.
9. Open **Settings** on the demo home to switch appearance, inspect About, or
   **Reset Demo**. Relaunching also resets the in-memory demo.

The initial library has 36 items, of which 24 match Vacation + Today + Photos.
Twelve of those are explicitly marked sample duplicates. Their repeated images
are intentional. Dates are fixture metadata relative to the demo scenario,
not EXIF values. Grant deadlines use the actual clock. A Session grant lasts
until revocation, reset or process exit; work advances only while the app is active.

## Verification boundary

The unit tests cover composed scope filters, draft isolation, pause/revoke,
denied deletion, exact-once demo approval, expiry, replacement of a Grant and
reset, plus lossless, repeat-safe recovery after revocation. They validate this UI state model only. They do not test protocol
authorization, cryptographic evidence, sandboxing or interoperability.

Visual/device validation is recorded separately in [VALIDATION.md](VALIDATION.md).
This sample does not change any normative ASP module, registry or conformance claim.

## Assets

See [ASSETS.md](ASSETS.md) for bundled photography sources and licensing.
All UI is rendered with SwiftUI; screenshots of the original concepts are not
embedded as interface elements. The agent mark is a neutral SF Symbol, not a
claim of an official OpenAI application identity.
