import Foundation
import Testing
@testable import AgentSurfacePlayground

@MainActor
struct DemoSessionTests {
    @Test func scopeComposesIndependentFilters() {
        let session = DemoSession()
        var scope = PhotoScope()
        #expect(session.matching(scope).count == 24)
        scope.date = .lastHour
        #expect(session.matching(scope).count == 8)
        scope.favoritesOnly = true
        #expect(session.matching(scope).count == 3)
        scope.media = .videos
        #expect(session.matching(scope).isEmpty)
    }

    @Test func draftChangesDoNotMutateActiveGrant() {
        let session = DemoSession()
        session.issue(GrantDraft())
        var edited = session.grant!
        edited.select(.fullAccess)
        #expect(session.grant?[rule: .delete] == .deny)
    }

    @Test func pauseAndRevocationStopProgress() {
        let session = DemoSession()
        session.issue(GrantDraft())
        session.tick()
        #expect(session.progress == 1)
        session.togglePause()
        session.tick()
        #expect(session.progress == 1)
        session.togglePause()
        session.tick()
        #expect(session.progress == 2)
        session.revoke()
        session.tick()
        #expect(session.progress == 2)
        #expect(!session.isAuthorized)
    }

    @Test func deniedDeletionDoesNotPresentApproval() {
        let session = DemoSession()
        session.issue(GrantDraft())
        session.requestDeletion()
        #expect(session.sheet != .approval)
        #expect(session.photos.count == 36)
    }

    @Test func approvalMovesOnlyCapturedScopedDuplicatesOnce() {
        let session = DemoSession()
        var draft = GrantDraft()
        draft.select(.organize)
        session.issue(draft)
        session.requestDeletion()
        #expect(session.pendingPhotos.count == 12)
        #expect(session.photos.count == 36)
        #expect(session.confirmDeletion())
        #expect(session.photos.count == 24)
        #expect(session.recentlyDeleted.count == 12)
        #expect(Set(session.photos.map(\.id)).isDisjoint(with: Set(session.recentlyDeleted.map(\.id))))
        #expect(session.photos.filter { $0.album == .weekends }.count == 12)
        #expect(!session.confirmDeletion())
        #expect(session.photos.count == 24)
    }

    @Test func revocationAndExpiryInvalidatePendingApproval() {
        for shouldRevoke in [true, false] {
            let session = DemoSession()
            var draft = GrantDraft()
            draft.select(.organize)
            draft.duration = .hour
            let issued = Date.now
            session.issue(draft, at: issued)
            session.requestDeletion()
            if shouldRevoke { session.revoke() }
            #expect(!session.confirmDeletion(at: shouldRevoke ? issued : issued.addingTimeInterval(3601)))
            #expect(session.photos.count == 36)
        }
    }

    @Test func newGrantInvalidatesOldApprovalAndResetRestoresLibrary() {
        let session = DemoSession()
        var draft = GrantDraft()
        draft.select(.organize)
        session.issue(draft)
        session.requestDeletion()
        session.issue(draft)
        #expect(!session.confirmDeletion())
        session.requestDeletion()
        #expect(session.confirmDeletion())
        session.reset()
        #expect(session.photos.count == 36)
        #expect(session.recentlyDeleted.isEmpty)
        #expect(session.receipts.isEmpty)
        #expect(session.grant == nil)
    }

    @Test func restoreAfterRevocationPreservesPhotosAndJournal() {
        let session = DemoSession()
        var draft = GrantDraft()
        draft.select(.organize)
        session.issue(draft)
        session.requestDeletion()
        #expect(session.confirmDeletion())
        let recoverable = session.recentlyDeleted
        session.revoke()
        session.restorePhotos([recoverable[0].id])
        #expect(session.photos.contains(recoverable[0]))
        #expect(session.recentlyDeleted.count == 11)
        session.restorePhotos(Set(recoverable.map(\.id)))
        #expect(session.photos == DemoPhoto.samples)
        #expect(session.recentlyDeleted.isEmpty)
        #expect(!session.isAuthorized)
        #expect(session.receipts.contains { $0.title == "Moved 12 photos to Recently Deleted" })
        #expect(session.receipts.first?.title == "Restored 11 photos")
        let records = session.receipts.count
        session.restorePhotos(Set(recoverable.map(\.id)))
        #expect(session.photos == DemoPhoto.samples)
        #expect(session.receipts.count == records)
    }


    @Test func missingViewPermissionOffersReviewWithoutSilentlyResuming() {
        for rule in [AccessRule.deny, .ask] {
            let session = DemoSession()
            var draft = GrantDraft()
            draft[rule: .view] = rule
            session.issue(draft)
            #expect(session.needsViewAccess)
            session.togglePause()
            #expect(session.sheet == .grant)
            #expect(session.state == .paused)
            session.tick()
            #expect(session.progress == 0)
            #expect(session.grant?[rule: .view] == rule)
            draft[rule: .view] = .allow
            session.issue(draft)
            #expect(!session.needsViewAccess)
            session.tick()
            #expect(session.progress == 1)
        }
    }

}
