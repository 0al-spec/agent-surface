import SwiftUI

/// Foreground controls track the task even when the system Live Activity isn't visible.
struct AgentActivityBar: View {
    let session: DemoSession
    let openAccess: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let activity = session.liveActivityState
        HStack(spacing: 4) {
            Button(action: openAccess) {
                HStack(spacing: 10) {
                    AgentMark(size: 29)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Skydive").font(.subheadline.weight(.semibold))
                        Text(detail(for: activity))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary.opacity(0.8))
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    if activity.canPauseOrResume {
                        Text("\(activity.progress) of \(activity.total)")
                            .font(.subheadline.monospacedDigit())
                            .fixedSize()
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : .snappy, value: activity.progress)
                    } else {
                        Image(systemName: session.needsViewAccess ? "lock.fill" : "checkmark.shield.fill")
                            .foregroundStyle(session.needsViewAccess ? .orange : .green)
                            .padding(.trailing, 8)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("photos.agentAccess")
            .accessibilityHint("Opens Agent Access")
            if activity.canPauseOrResume {
                Button(action: session.togglePause) {
                    ZStack {
                        Circle().stroke(.primary.opacity(0.18), lineWidth: 2.5)
                        Circle()
                            .trim(from: 0, to: CGFloat(activity.progress) / CGFloat(max(1, activity.total)))
                            .stroke(activity.status == .paused ? Color.orange : Color.accentColor,
                                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion ? nil : .linear(duration: 0.7), value: activity.progress)
                        Image(systemName: activity.status == .paused ? "play.fill" : "pause.fill")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .frame(width: 28, height: 28)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(activity.status == .paused ? "Resume Skydive" : "Pause Skydive")
                .accessibilityIdentifier("photos.pauseResume")
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 17)
        .padding(.trailing, 9)
    }

    private func detail(for activity: AgentActivityAttributes.ContentState) -> LocalizedStringResource {
        switch activity.status {
        case .completed:
            if activity.progress == 1 {
                return activity.organizing ? "Organized 1 photo" : "Reviewed 1 photo"
            }
            return activity.organizing ? "Organized \(activity.progress) photos" : "Reviewed \(activity.progress) photos"
        case .paused: return "Paused"
        default: return activity.title
        }
    }
}

struct ActivitySheet: View {
    let session: DemoSession
    @State private var confirmRevoke = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PassportHeader()
                    GrantStatusRow(session: session)
                    AgentProgressRow(session: session)
                    LabeledContent("Processing", value: "On this device")
                    LabeledContent("Live Activity", value: session.liveActivityMessage)
                        .accessibilityIdentifier("activity.systemStatus")
                        .accessibilityValue(session.liveActivityMessage)
                    if !session.usesNativeActivity && (session.state == .running || session.state == .paused) {
                        Button("Show Live Activity") { DemoRuntime.shared.retryLiveActivity() }
                    }
                }
                Section("Access") {
                    if let grant = session.grant {
                        NavigationLink {
                            GrantedScopeDetail(session: session)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(grant.scope.summary).font(.headline)
                                    Text("\(session.scopedPhotos.count) matching items").font(.subheadline).foregroundStyle(.secondary)
                                }
                            } icon: { Image(systemName: "photo.on.rectangle") }
                        }
                        PermissionSummary(grant: grant)
                    }
                    NavigationLink { ProtocolDetails(session: session) } label: {
                        Label("Protocol Details", systemImage: "doc.text.magnifyingglass")
                    }.accessibilityIdentifier("activity.protocol")
                    Button(session.isAuthorized ? "Edit Access" : "Grant Access Again",
                           systemImage: "slider.horizontal.3") {
                        session.sheet = .grant
                    }
                    .accessibilityIdentifier("activity.editAccess")
                }
                if session.isAuthorized {
                    Section {
                        Button("Review Duplicates", systemImage: "square.on.square") { session.requestDeletion() }
                            .accessibilityIdentifier("activity.reviewDuplicates")
                    } footer: {
                        if session.grant?[rule: .view] != .allow {
                            Text("Allow View Photos in Edit Access to start working.")
                        } else if session.grant?[rule: .delete] == .deny {
                            Text("Moving photos to Trash is denied. Edit Access to require approval instead.")
                        }
                    }
                }
                Section {
                    Label("Skydive cannot permanently erase photos.", systemImage: "arrow.uturn.backward.circle")
                        .font(.subheadline)
                    Button("Recently Deleted · \(session.recentlyDeleted.count) items") { session.sheet = .trash }
                    Button("Open Activity Log", systemImage: "clock.arrow.circlepath") { session.sheet = .history }
                        .accessibilityIdentifier("activity.log")
                }
                Section("Recent activity") {
                    ForEach(session.recentActivity) { item in
                        NavigationLink {
                            switch item.id {
                            case .event:
                                ReceiptDetail(receipt: item.latest)
                            case .progress:
                                ProgressReceipts(session: session, group: item.id)
                            }
                        } label: {
                            switch item.id {
                            case .event:
                                ReceiptRow(receipt: item.latest)
                            case .progress(_, let action):
                                RecentProgressRow(action: action, count: item.photoIDs.count, date: item.latest.date)
                            }
                        }
                    }
                }
                if session.isAuthorized {
                    Section {
                        Button("Revoke Access", role: .destructive) { confirmRevoke = true }
                            .accessibilityIdentifier("activity.revoke")
                    }
                }
            }
            .navigationTitle("Agent Access")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
            .confirmationDialog("Revoke Skydive’s access?", isPresented: $confirmRevoke, titleVisibility: .visible) {
                Button("Revoke Access", role: .destructive) { session.revoke() }
            } message: { Text("The agent will stop. Your photos and completed changes will remain.") }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct AgentProgressRow: View {
    let session: DemoSession
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stack = session.needsViewAccess || typeSize > .xLarge
        let layout = stack ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            progress
            if session.isAuthorized {
                if session.needsViewAccess {
                    Button("Review Access", action: session.togglePause)
                        .accessibilityIdentifier("activity.reviewAccess")
                } else if session.liveActivityState.canPauseOrResume {
                    let paused = session.state == .paused
                    Button(action: session.togglePause) {
                        HStack(spacing: 5) {
                            Image(systemName: paused ? "play.fill" : "pause.fill")
                                .imageScale(.small)
                                .accessibilityHidden(true)
                            Text(paused ? "Resume" : "Pause")
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 80)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("activity.pauseResume")
                }
            }
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(.blue)
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(session.statusTitle)
                Spacer(minLength: 8)
                Text("\(session.progress) of \(session.workTotal)")
                    .monospacedDigit()
                    .fixedSize(horizontal: true, vertical: false)
            }
            .font(.subheadline)
            ProgressView(value: Double(session.progress), total: Double(max(1, session.workTotal)))
                .tint(session.state == .paused ? .orange : .green)
                .accessibilityIdentifier("activity.progress")
                .accessibilityValue("\(session.progress)")
        }
    }
}

struct GrantStatusRow: View {
    let session: DemoSession
    var body: some View {
        HStack {
            Label {
                Text(session.isAuthorized ? "Active Grant" : session.state == .expired ? "Expired" : "Revoked")
            } icon: { Circle().fill(session.isAuthorized ? .green : .secondary).frame(width: 9, height: 9) }
            Spacer()
            Text(session.timeRemaining).font(.subheadline).foregroundStyle(.secondary)
        }.padding(.vertical, 3)
    }
}

struct PermissionSummary: View {
    let grant: GrantDraft
    var body: some View {
        VStack(spacing: 10) {
            ForEach(PhotoAction.allCases) { action in
                HStack {
                    Label { Text(action.title) } icon: { Image(systemName: action.symbol).frame(width: 22) }
                    Spacer()
                    Text(grant[rule: action].title)
                        .foregroundStyle(grant[rule: action] == .deny ? .secondary : .primary)
                }.font(.subheadline)
            }
        }.padding(.vertical, 5)
    }
}

struct GrantedScopeDetail: View {
    let session: DemoSession
    @State private var selection: DemoPhoto?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(session.grant?.scope.summary ?? "").font(.title2.bold()).padding(.horizontal)
                PhotoGrid(photos: session.scopedPhotos, selection: $selection)
            }
        }
        .navigationTitle("Granted Photos")
        .sheet(item: $selection) { PhotoDetail(photo: $0) }
    }
}

private struct RecentProgressRow: View {
    let action: PhotoAction
    let count: Int
    let date: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: count)
                HStack(spacing: 4) {
                    Text(action == .organize ? "Skydive Picks ·" : "Photos ·")
                    Text(date, style: .time)
                }.font(.caption).foregroundStyle(.secondary)
            }
        } icon: { Image(systemName: action.symbol) }
        .padding(.vertical, 4)
    }

    private var title: LocalizedStringResource {
        if action == .organize {
            return count == 1 ? "Organized 1 photo" : "Organized \(count) photos"
        }
        return count == 1 ? "Viewed 1 photo" : "Viewed \(count) photos"
    }
}

private struct ProgressReceipts: View {
    let session: DemoSession
    let group: RecentActivity.ID

    var body: some View {
        List(session.receipts.filter { $0.activityID == group }) { receipt in
            NavigationLink {
                ReceiptDetail(receipt: receipt)
            } label: {
                HStack(spacing: 12) {
                    if let id = receipt.protocolEvidence?.invocation.photoIDs.first,
                       let photo = DemoPhoto.samples.first(where: { $0.id == id }) {
                        PhotoTile(photo: photo)
                            .frame(width: 48, height: 48)
                            .clipShape(.rect(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(photo.displayName)
                            Text("Photo \(id + 1)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(receipt.date, format: .dateTime.hour().minute().second())
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Photo Receipts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReceiptRow: View {
    let receipt: DemoReceipt
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(receipt.title).font(.subheadline.weight(.medium))
                HStack(spacing: 4) {
                    Text(receipt.protocolEvidence?.appReceipt != nil ? "Photos receipt ·" : receipt.protocolEvidence != nil ? "ASP decision ·" : "Local activity ·")
                    Text(receipt.date, style: .time)
                }.font(.caption).foregroundStyle(.secondary)
            }
        } icon: { Image(systemName: receipt.symbol) }
        .padding(.vertical, 4)
    }
}

struct ReceiptDetail: View {
    let receipt: DemoReceipt
    var body: some View {
        List {
            Section {
                Label(receipt.title, systemImage: receipt.symbol).font(.headline)
                Text(receipt.detail)
            }
            Section {
                LabeledContent("Agent", value: "Skydive")
                LabeledContent("Application", value: "Photos")
                LabeledContent("Time") { Text(receipt.date, style: .time) }
                LabeledContent("Record ID", value: String(receipt.id.uuidString.prefix(8)))
            } header: { Text("Record") }
            footer: {
                if receipt.protocolEvidence == nil { Text("A local UI or owner activity record. This entry is not an ASP action receipt.") }
            }
            if let evidence = receipt.protocolEvidence {
                ProtocolReceiptDetails(exchange: evidence, grant: receipt.grantDocument)
            }
        }
        .navigationTitle("Activity Details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ApprovalSheet: View {
    let session: DemoSession
    @State private var selection: DemoPhoto?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    PassportHeader(compact: true)
                    Image(systemName: "trash").font(.system(size: 34)).foregroundStyle(.red)
                    VStack(spacing: 10) {
                        Text("Move \(session.pendingPhotos.count) photos to Trash?").font(.title.bold())
                        Text("Skydive identified these photos as duplicates.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }.multilineTextAlignment(.center)
                    HStack(spacing: 6) {
                        ForEach(Array(session.pendingPhotos.prefix(3))) { photo in
                            PhotoTile(photo: photo).clipShape(.rect(cornerRadius: 13))
                        }
                    }
                    NavigationLink("Review All \(session.pendingPhotos.count) Photos") {
                        ScrollView { PhotoGrid(photos: session.pendingPhotos, selection: $selection) }
                            .navigationTitle("Selected Duplicates")
                    }
                    ApprovalExplanation(requiresApproval: session.grant?[rule: .delete] == .ask)
                }
                .padding(.horizontal, 22).padding(.top, 10).padding(.bottom, 20)
                .frame(maxWidth: 560).frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 13) {
                    PrimaryAction(title: "Move \(session.pendingPhotos.count) to Trash", destructive: true,
                                  disabled: !session.isAuthorized || session.pendingPhotos.isEmpty) {
                        session.confirmDeletion()
                    }
                    Button("Don't Allow") { session.declineDeletion() }.padding(.bottom, 5)
                }.padding(.horizontal, 22).padding(.top, 10).background(.bar)
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
            .sheet(item: $selection) { PhotoDetail(photo: $0) }
        }
        .presentationDragIndicator(.visible)
    }
}

struct ApprovalExplanation: View {
    let requiresApproval: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield").font(.title2)
            VStack(alignment: .leading, spacing: 5) {
                Text(requiresApproval ? "Approval required · Recoverable" : "Recoverable change").font(.headline)
                Text("Photos will move to Recently Deleted. You can restore them at any time in this demo. Skydive cannot erase them permanently. This action will be recorded in Activity Log.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22))
    }
}


struct ActivityLogSheet: View {
    let session: DemoSession
    @State private var review: PhotoChange?

    var body: some View {
        NavigationStack {
            List {
                let changes = session.asp.state.pendingChanges
                if !changes.isEmpty {
                    Section {
                        ForEach(changes) { change in
                            Button { review = change } label: {
                                ChangeRow(change: change)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("history.review.\(change.action.rawValue)")
                        }
                    } header: {
                        Text("Changes you can undo")
                    } footer: {
                        Text("Undo keeps the original receipts. It doesn’t change Skydive’s access or stop work in progress.")
                    }
                }
                Section("History") {
                    if session.receipts.isEmpty {
                        Text("No activity yet").foregroundStyle(.secondary)
                    }
                    ForEach(session.receipts) { receipt in
                        NavigationLink { ReceiptDetail(receipt: receipt) } label: { ReceiptRow(receipt: receipt) }
                    }
                }
                Section { Button("Open Recently Deleted") { session.sheet = .trash } }
            }
            .navigationTitle("Activity Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
            .navigationDestination(item: $review) { change in
                ChangeReview(change: change, session: session)
            }
        }
    }
}

private extension PhotoChange {
    var photos: [DemoPhoto] {
        DemoPhoto.samples.filter { sources[$0.id] != nil }
    }

    var destination: LocalizedStringResource {
        action == .organize ? "Skydive Picks" : "Recently Deleted"
    }

    var undoTitle: LocalizedStringResource {
        if action == .organize { return "Undo Addition" }
        return sources.count == 1 ? "Restore Photo" : "Restore Photos"
    }
}

private struct ChangeRow: View {
    let change: PhotoChange

    var body: some View {
        HStack(spacing: 14) {
            SelectionThumbnails(photos: change.photos)
            VStack(alignment: .leading, spacing: 3) {
                Text(change.destination).font(.headline)
                HStack(spacing: 4) {
                    Text(change.sources.count == 1 ? "1 photo" : "\(change.sources.count) photos")
                    Text("·")
                    Text(change.date, format: .dateTime.month(.abbreviated).day().hour().minute())
                }
                .font(.caption).foregroundStyle(.secondary)
                Text(change.undoTitle).font(.subheadline.weight(.medium)).foregroundStyle(.tint)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }
}

/// Freeze the preview when the row opens. Later additions are a separate decision.
private struct ChangeReview: View {
    let change: PhotoChange
    let session: DemoSession
    @State private var selection: DemoPhoto?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text(change.sources.count == 1 ? "1 photo" : "\(change.sources.count) photos")
                        .font(.title2.bold())
                    Text(change.action == .organize
                         ? "Remove these items from Skydive Picks. The originals stay in Photos."
                         : "Return these items to their original albums in Photos.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 22).padding(.top, 16)
                PhotoGrid(photos: change.photos, selection: $selection, columns: min(3, change.sources.count),
                          identifierPrefix: "history.photo")
            }
        }
        .navigationTitle(Text(change.destination))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selection) { PhotoDetail(photo: $0) }
        .safeAreaInset(edge: .bottom) {
            PrimaryAction(title: change.undoTitle) {
                session.undo(change)
                dismiss()
            }
            .accessibilityIdentifier("history.undo")
            .padding(.horizontal, 22).padding(.vertical, 12)
        }
    }
}

struct RecentlyDeletedSheet: View {
    let session: DemoSession
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Recoverable, never erased by the agent", systemImage: "arrow.uturn.backward.circle")
                        .font(.headline)
                    Text("Restore photos to their original albums whenever you want. Skydive has no permission to permanently delete them.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if session.recentlyDeleted.isEmpty {
                    ContentUnavailableView("No Recently Deleted Photos", systemImage: "trash", description: Text("Photos moved here by Skydive will remain recoverable."))
                } else {
                    Section("\(session.recentlyDeleted.count) photos") {
                        ForEach(session.recentlyDeleted) { photo in
                            HStack(spacing: 12) {
                                PhotoArtwork(photo: photo)
                                    .frame(width: 48, height: 48).clipShape(.rect(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(photo.displayName).font(.subheadline)
                                    Text(photo.album.rawValue).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button { session.restorePhotos([photo.id]) } label: {
                                    Image(systemName: "arrow.uturn.backward")
                                }.buttonStyle(.borderless)
                                    .accessibilityLabel("Restore \(photo.displayName)")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Recently Deleted")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if !session.recentlyDeleted.isEmpty {
                    PrimaryAction(title: "Restore All Photos") {
                        session.restorePhotos(Set(session.recentlyDeleted.map(\.id)))
                    }.padding(.horizontal, 20).padding(.vertical, 12).background(.bar)
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
        }
    }
}
