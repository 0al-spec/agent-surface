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

    @Test func approvalDeletesOnlyCapturedScopedDuplicatesOnce() {
        let session = DemoSession()
        var draft = GrantDraft()
        draft.select(.organize)
        session.issue(draft)
        session.requestDeletion()
        #expect(session.pendingPhotos.count == 12)
        #expect(session.photos.count == 36)
        #expect(session.confirmDeletion())
        #expect(session.photos.count == 24)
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
        #expect(session.receipts.isEmpty)
        #expect(session.grant == nil)
    }
}
