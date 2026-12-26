# Validation

Validated on 2026-12-26 with Xcode 27.1 (27A9275), using an iPhone Air
simulator running iOS 27.0. Deployment target is iOS 26. All build products,
intermediates and test result bundles were routed to an isolated TB5 checkout
directory, including explicit SYMROOT and OBJROOT overrides.

## Executed checks

- `xcodebuild ... CODE_SIGNING_ALLOWED=NO build`: passed.
- `xcodebuild ... -only-testing:AgentSurfacePlaygroundTests test`: 7 Swift
  Testing tests passed, covering scope composition, draft isolation,
  pause/revoke, denied deletion, exact-once approval, expiry and reset.
- `xcodebuild ... -only-testing:AgentSurfacePlaygroundUITests
  -parallel-testing-enabled NO test`: 2 UI tests passed, zero failures.
- The UI journey opens Photos from the demo home, chooses Organize, changes
  the date scope and checks its count, applies the grant, pauses/resumes work,
  approves the 12 selected duplicates, checks the resulting library count
  and receipt, and revokes access.
- A separate UI test selects dark appearance and opens the Grant sheet.
  Twelve full-screen screenshots were captured as XCTest attachments.

Visual review found a home-screen wallpaper/safe-area issue, a verbose scope
footer and toolbar edges behind the expanded activity capsule. The wallpaper
was moved into a background, the footer shortened, and the Photos navigation
bar hidden while the capsule is expanded. UI checks were repeated after fixes.

## Evidence and limits

Local evidence includes build/test logs, `tests.xcresult`, `ui-final.xcresult`
and the targeted follow-up `ui-polish.xcresult`,
and exported screenshots. These generated artifacts are not checked into Git.
Xcode's MCP integration required separate project approval, so interaction
verification used command-line XCUITest instead.

This verifies the sample's in-memory state model and simulator interaction.
Physical iPhone installation, iPad layout, the complete accessibility matrix
and older supported OS versions were not tested. No ASP protocol, external
authorization, cryptographic receipt or sandbox enforcement was exercised.
The activity capsule is an in-app simulation, not an ActivityKit extension.
