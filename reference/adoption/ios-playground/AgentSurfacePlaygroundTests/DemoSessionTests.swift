import Foundation
import Testing
@testable import AgentSurfacePlayground

@MainActor
struct DemoSessionTests {
    private var russian: Bool { Bundle.main.preferredLocalizations.first == "ru" }

    @Test func islandReservesCameraAndReflowsStatusItems() {
        var state = AgentActivityAttributes.ContentState(status: .running, progress: 9, total: 24,
                                                        organizing: true, scope: "", expiresAt: nil)
        let narrow = HomeIslandLayout(width: 420, state: state)
        state.progress = 10
        let wide = HomeIslandLayout(width: 420, state: state)
        #expect(narrow.showsCellular && !wide.showsCellular)
        #expect(narrow.clockScale == 1 && narrow.indicatorScale == 1)
        #expect(wide.clockScale < narrow.clockScale && wide.indicatorScale < narrow.indicatorScale)
        #expect(wide.leftSpace < narrow.leftSpace && wide.rightSpace < narrow.rightSpace)
        state.status = .paused
        let paused = HomeIslandLayout(width: 420, state: state)
        #expect(paused.trailing == 0 && paused.leftSpace == narrow.leftSpace)
        for row in [narrow, wide, paused] {
            #expect(row.leftSpace + row.capsuleWidth + row.rightSpace == row.screenWidth)
            #expect(row.leftSpace + row.leading == (row.screenWidth - HomeIslandLayout.cameraWidth) / 2)
        }
    }

    @Test func localizedCountsAndLegacyEvents() throws {
        let counts = [1, 2, 5, 11, 21, 22, 25]
        let items = counts.map { count in String(localized: "\(count) items") }
        let expected = russian
            ? ["1 объект", "2 объекта", "5 объектов", "11 объектов", "21 объект", "22 объекта", "25 объектов"]
            : ["1 item", "2 items", "5 items", "11 items", "21 items", "22 items", "25 items"]
        #expect(items == expected)
        let legacy = DemoReceipt(symbol: "checkmark.shield", date: .now, legacyTitle: "Access granted",
                                 legacyDetail: "Vacation · Today. 24 exact items. Issued by this device’s local ASP authority.")
        let saved = try JSONEncoder().encode(legacy)
        let receipt = try JSONDecoder().decode(DemoReceipt.self, from: saved)
        #expect(receipt.title == (russian ? "Доступ предоставлен" : "Access granted"))
        #expect(receipt.detail.contains(russian ? "Отпуск · Сегодня" : "Vacation · Today"))
        #expect(receipt.detail.contains("24"))
    }

    @Test func mortgageCanBeExcludedBeforeIssuingTodaysGrant() throws {
        let session = DemoSession()
        var draft = GrantDraft.todaysOrganization
        let candidates = session.matching(draft.scope)
        let bills = candidates.filter(\.isMortgageStatement)
        let bill = try #require(bills.first)
        #expect(candidates.count == 24)
        #expect(bills.count == 1)
        #expect(!bill.isDuplicate)
        draft.scope.setIncluded(false, ids: [bill.id])
        session.issue(draft)
        #expect(session.workTotal == 23)
        #expect(session.asp.active?.photoIDs.contains(bill.id) == false)
        #expect(session.checkScopeEnforcement().contains(bill.displayName))
        #expect(session.asp.exchanges.last?.invocation.photoIDs == [bill.id])
        #expect(session.asp.exchanges.last?.denial == "resource_out_of_scope")
        for _ in 0..<46 { session.tick() }
        #expect(session.organizedPhotos.count == 23)
        #expect(!session.organizedPhotos.contains(bill))
        #expect(session.photos.contains(bill))
    }

    @Test func recentProgressCountsPhotosPerGrantAndKeepsIndividualEvidence() throws {
        let session = DemoSession()
        session.issue(.todaysOrganization)
        session.tick()
        session.tick()
        let first = try #require(session.recentActivity.first)
        #expect(first.photoIDs == [0])
        for _ in 0..<20 { session.tick() }
        let updated = try #require(session.recentActivity.first)
        #expect(updated.id == first.id)
        #expect(updated.photoIDs.count == session.progress)
        #expect(updated.photoIDs.count == 11)
        #expect(updated.latest.id != first.latest.id)
        #expect(session.receipts.filter { $0.activityID == first.id }.count == 11)
        #expect(session.recentActivity.count == 2)
        session.togglePause()
        session.tick()
        #expect(session.recentActivity.first?.latest.event == .pause(true, .owner))
        #expect(session.recentActivity[1].photoIDs.count == 11)
        session.togglePause()
        session.tick()
        session.tick()
        #expect(session.recentActivity.first?.photoIDs.count == 12)
        #expect(session.checkScopeEnforcement().contains(russian ? "не входит в выборку" : "outside this Grant"))
        #expect(session.recentActivity.first?.latest.protocolEvidence?.denial == "resource_out_of_scope")
        #expect(session.recentActivity.count == 5)
        session.issue(.todaysOrganization)
        session.tick()
        session.tick()
        #expect(session.recentActivity.first?.photoIDs == [0])
        #expect(session.recentActivity.first?.id != first.id)
        #expect(session.recentActivity.first { $0.id == first.id }?.photoIDs.count == 12)
    }

    @Test func excludedPhotoAndUndoneAdditionsStayOutOfRunningTask() throws {
        let session = DemoSession()
        var draft = GrantDraft.todaysOrganization
        draft.scope.setIncluded(false, ids: [0, 3])
        session.issue(draft)
        #expect(session.workTotal == 22)
        #expect(session.checkScopeEnforcement().contains(russian ? "не входит в выборку" : "outside this Grant"))
        #expect(session.asp.exchanges.last?.invocation.photoIDs == [0])
        #expect(!session.duplicatePhotos.contains { $0.id == 3 })
        for _ in 0..<4 { session.tick() }
        let change = try #require(session.asp.state.pendingChanges.first)
        #expect(change.photoIDs == [1, 2])
        session.undo(change)
        #expect(session.receipts.first?.protocolEvidence == nil)
        #expect(session.receipts.first?.event == .undone(.organize, 2))
        #expect(session.state == .running)
        for _ in 0..<40 { session.tick() }
        #expect(session.state == .completed)
        #expect(session.progress == 22)
        #expect(session.organizedPhotos.map(\.id) == Array(4..<24))
        #expect(session.asp.exchanges.filter(\.succeeded).count == 22)
    }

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

    @Test func chatProposesTodayWithoutIssuingAccess() {
        let session = DemoSession()
        let proposal = GrantDraft.todaysOrganization
        #expect(proposal.preset == .organize)
        #expect(proposal.scope == PhotoScope(album: .all, date: .today, media: .photos))
        #expect(proposal[rule: .view] == .allow)
        #expect(proposal[rule: .organize] == .allow)
        #expect(proposal[rule: .delete] == .ask)
        #expect(session.matching(proposal.scope).count == 24)
        #expect(!session.isAuthorized)
        #expect(session.grant == nil)
        #expect(session.receipts.isEmpty)
    }

    @Test func organizationTakesTwoTicksPerPhotoAndReviewStillTakesOne() {
        let start = Date.now
        for draft in [GrantDraft.todaysOrganization, GrantDraft()] {
            let session = DemoSession()
            session.issue(draft, at: start)
            let ticks = draft.preset == .organize ? 2 : 1
            for second in 1...(24 * ticks) {
                session.tick(at: start.addingTimeInterval(Double(second)))
                #expect(session.progress == second / ticks)
                if session.progress > 0 {
                    #expect(session.recentActivity.first?.photoIDs.count == session.progress)
                }
                #expect(session.state == (second == 24 * ticks ? .completed : .running))
            }
            #expect(session.asp.exchanges.count == 24)
        }
    }

    @Test func organizationChecksExpiryOnEveryTickAndDoesNotCarryTimeAcrossGrants() {
        let session = DemoSession()
        var draft = GrantDraft.todaysOrganization
        draft.duration = .hour
        let start = Date.now
        session.issue(draft, at: start)
        session.tick(at: start)
        session.issue(draft, at: start)
        session.tick(at: start.addingTimeInterval(1))
        #expect(session.progress == 0)
        session.tick(at: start.addingTimeInterval(2))
        #expect(session.progress == 1)
        session.tick(at: start.addingTimeInterval(3600))
        #expect(session.state == .expired)
        #expect(session.progress == 1)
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
        #expect(session.receipts.contains { $0.title == (russian ? "В «Недавно удалённые» перенесено 12 фото" : "Moved 12 photos to Recently Deleted") })
        #expect(session.receipts.first?.event == .restored(11))
        let records = session.receipts.count
        session.restorePhotos(Set(recoverable.map(\.id)))
        #expect(session.photos == DemoPhoto.samples)
        #expect(session.receipts.count == records)
    }


    @Test func missingViewPermissionOffersReviewWithoutSilentlyResuming() {
        for rule in [AccessRule.deny, .ask] {
            let session = DemoSession()
            var draft = GrantDraft()
            draft[rule: .organize] = .allow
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
            #expect(session.progress == 0)
            session.tick()
            #expect(session.progress == 1)
        }
    }

    @Test func liveActivityCommandsAreIdempotentAndBoundToGrant() {
        let session = DemoSession()
        session.issue(GrantDraft())
        let firstGrant = session.grantID
        #expect(session.setPaused(true, for: firstGrant))
        let receiptCount = session.receipts.count
        #expect(session.setPaused(true, for: firstGrant))
        #expect(session.state == .paused)
        #expect(session.receipts.count == receiptCount)
        #expect(session.setPaused(false, for: firstGrant))
        session.tick()
        #expect(session.progress == 1)
        session.issue(GrantDraft())
        #expect(!session.setPaused(true, for: firstGrant))
        #expect(session.state == .running)
    }

    @Test func liveActivityCannotResumeExpiredRevokedOrDeniedAccess() {
        let session = DemoSession()
        var grant = GrantDraft()
        grant.duration = .hour
        let start = Date.now
        session.issue(grant, at: start)
        #expect(!session.setPaused(false, for: session.grantID, at: start.addingTimeInterval(3601)))
        #expect(session.state == .expired)
        session.issue(grant)
        session.revoke()
        #expect(!session.setPaused(false, for: session.grantID))
        grant[rule: .organize] = .allow
        grant[rule: .view] = .deny
        session.issue(grant)
        #expect(!session.setPaused(false, for: session.grantID))
        #expect(session.progress == 0)
        #expect(session.liveActivityState.status == .needsAccess)
    }

    @Test func coldLaunchRestoresPhotosAndGrantButInvalidatesApproval() throws {
        let authorityStore = ASPMemoryStore()
        let session = DemoSession(asp: ASPSystem(storage: authorityStore))
        var grant = GrantDraft()
        grant.select(.organize)
        session.issue(grant)
        session.tick()
        session.tick()
        session.requestDeletion()
        #expect(session.confirmDeletion())
        let data = try JSONEncoder().encode(session.snapshot)
        let saved = try JSONDecoder().decode(DemoSessionSnapshot.self, from: data)
        #expect(saved == session.snapshot)
        let restored = DemoSession(asp: ASPSystem(storage: authorityStore))
        restored.restore(saved)
        #expect(restored.grantID == session.grantID)
        #expect(restored.state == .paused)
        #expect(restored.progress == 1)
        #expect(restored.recentlyDeleted.count == 12)
        #expect(Set(restored.receipts.map(\.title)) == Set(session.receipts.map(\.title)))
        #expect(restored.approvedPhotoIDs.isEmpty)
        #expect(restored.sheet == nil)
        #expect(!restored.confirmDeletion())
        #expect(restored.setPaused(false, for: restored.grantID))
    }

    @Test func backgroundExpirationPausesWithoutInventingProgress() {
        let session = DemoSession()
        session.issue(GrantDraft())
        session.tick()
        session.pauseForBackgroundLimit()
        session.tick()
        #expect(session.progress == 1)
        #expect(session.liveActivityState.status == .paused)
        #expect(session.receipts.first?.event == .pause(true, .background))
        session.reset()
        #expect(session.grant == nil)
        #expect(session.liveActivityState.status == .revoked)
    }
}
