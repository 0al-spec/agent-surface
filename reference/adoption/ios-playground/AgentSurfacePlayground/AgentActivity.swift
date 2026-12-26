import SwiftUI

enum DemoSurface {
    static let canvas = Color(uiColor: .systemBackground)
    static let activity = Color(uiColor: .secondarySystemBackground)
    static let activityOutline = Color.primary.opacity(0.10)
    static let activityShadow = Color.black.opacity(0.18)
}

/// Floats within the foreground screen's content area without changing its safe area or navigation.
struct InAppActivityOverlay: ViewModifier {
    let session: DemoSession
    var isActive = true

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if isActive && session.isAuthorized && !session.usesNativeActivity {
                AgentIsland(session: session)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.opacity)
            }
        }
    }
}

struct AgentIsland: View {
    @Bindable var session: DemoSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 16) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82)) {
                    session.islandExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "asterisk").font(.title3)
                    Text(session.statusTitle).font(.subheadline.weight(.medium)).lineLimit(1)
                    Spacer(minLength: 8)
                    Image(systemName: session.state == .paused ? "pause.circle" : "checkmark.shield")
                        .foregroundStyle(session.state == .paused ? .orange : .green)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.islandExpanded ? "Collapse agent activity" : "Expand agent activity")
            .accessibilityIdentifier("agent.island")
            if session.islandExpanded {
                ExpandedIsland(session: session)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .foregroundStyle(.primary)
        .padding(session.islandExpanded ? 20 : 14)
        .frame(maxWidth: session.islandExpanded ? 420 : 300)
        .background(DemoSurface.activity, in: .rect(cornerRadius: session.islandExpanded ? 32 : 26))
        .overlay {
            RoundedRectangle(cornerRadius: session.islandExpanded ? 32 : 26)
                .strokeBorder(DemoSurface.activityOutline, lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        .shadow(color: DemoSurface.activityShadow, radius: 16, y: 8)
        .frame(maxWidth: .infinity)
    }
}

struct ExpandedIsland: View {
    let session: DemoSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(spacing: 15) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Skydive").font(.title3.bold())
                    Text(session.needsViewAccess ? "Allow View Photos to start" : "Working in Photos").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(session.timeRemaining).font(.caption).foregroundStyle(.green)
            }
            HStack {
                Text("Scope").foregroundStyle(.secondary)
                Spacer()
                Text(session.grant?.scope.summary ?? "").lineLimit(1).minimumScaleFactor(0.8)
            }.font(.subheadline)
            VStack(spacing: 7) {
                HStack {
                    Text(session.statusTitle)
                    Spacer()
                    Text("\(session.progress) of \(session.workTotal)").monospacedDigit()
                }.font(.caption).foregroundStyle(.secondary)
                ProgressView(value: Double(session.progress), total: Double(max(1, session.workTotal)))
                    .tint(.green)
                    .animation(reduceMotion ? nil : .linear(duration: 0.7), value: session.progress)
                    .accessibilityIdentifier("agent.progress")
                    .accessibilityValue("\(session.progress)")
            }
            HStack(spacing: 10) {
                Button {
                    if session.state == .completed { session.sheet = .activity }
                    else { session.togglePause() }
                } label: {
                    Label(session.state == .completed ? "Activity" : session.needsViewAccess ? "Review Access" : session.state == .paused ? "Resume" : "Pause",
                          systemImage: session.state == .completed ? "list.bullet" : session.needsViewAccess ? "lock" : session.state == .paused ? "play.fill" : "pause.fill")
                        .font(.subheadline).frame(maxWidth: .infinity).padding(.vertical, 5)
                }
                .buttonStyle(.glass)
                Button { session.sheet = .activity } label: {
                    Label("Access", systemImage: "checkmark.shield")
                        .font(.subheadline).frame(maxWidth: .infinity).padding(.vertical, 5)
                }.buttonStyle(.glass)
            }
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
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(session.statusTitle)
                            Spacer()
                            Text("\(session.progress) of \(session.workTotal)").monospacedDigit()
                        }.font(.subheadline)
                        ProgressView(value: Double(session.progress), total: Double(max(1, session.workTotal)))
                            .tint(.green)
                            .accessibilityIdentifier("activity.progress")
                            .accessibilityValue("\(session.progress)")
                    }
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
                }
                if session.isAuthorized {
                    Section {
                        if session.state != .completed {
                            Button(session.needsViewAccess ? "Review Access" : session.state == .paused ? "Resume Agent" : "Pause Agent",
                                   systemImage: session.state == .paused ? "play" : "pause") {
                                session.togglePause()
                            }
                        }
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
                }
                Section("Recent activity") {
                    ForEach(session.recentActivity) { receipt in
                        NavigationLink { ReceiptDetail(receipt: receipt) } label: { ReceiptRow(receipt: receipt) }
                    }
                }
                Section {
                    Button(session.isAuthorized ? "Edit Access" : "Grant Access Again") { session.sheet = .grant }
                    if session.isAuthorized {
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
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Your agent’s activity, in one place.", systemImage: "clock.arrow.circlepath")
                    Text("Review access changes and completed actions. Photos moved to Recently Deleted can be restored, even after access is revoked.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Open Recently Deleted") { session.sheet = .trash }
                }
                Section("This session") {
                    if session.receipts.isEmpty {
                        Text("No activity yet").foregroundStyle(.secondary)
                    }
                    ForEach(session.receipts) { receipt in
                        NavigationLink { ReceiptDetail(receipt: receipt) } label: { ReceiptRow(receipt: receipt) }
                    }
                }
            }
            .navigationTitle("Activity Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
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
                                Image(photo.asset).resizable().scaledToFill()
                                    .frame(width: 48, height: 48).clipShape(.rect(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(photo.name).font(.subheadline)
                                    Text(photo.album.rawValue).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button { session.restorePhotos([photo.id]) } label: {
                                    Image(systemName: "arrow.uturn.backward")
                                }.buttonStyle(.borderless)
                                    .accessibilityLabel("Restore \(photo.name)")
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
