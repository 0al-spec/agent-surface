import SwiftUI

@main
struct AgentSurfacePlaygroundApp: App {
    @State private var session = DemoRuntime.shared.session

    var body: some Scene {
        WindowGroup {
            DemoShell(session: session)
        }
    }
}

private enum DemoApp: String, Identifiable {
    case photos, skydive, settings, access
    var id: String { rawValue }
}

struct DemoShell: View {
    @Bindable var session: DemoSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var app: DemoApp?
    @State private var chatRequest: DemoSheet?

    var body: some View {
        HomeScreen(session: session, isActive: app == nil,
                   openPhotos: { app = .photos },
                   openChat: { app = .skydive },
                   openAccess: { app = .access },
                   openSettings: { app = .settings })
        .accessibilityElement(children: .contain)
        .accessibilityHidden(app != nil)
        .modifier(DemoPresentation(session: session, isActive: app == nil))
        .background { HomeWallpaper() }
        .fullScreenCover(item: $app) { destination in
            switch destination {
            case .photos:
                photos()
            case .access:
                photos(presenting: session.isAuthorized ? .activity : .grant)
            case .skydive:
                SkydiveChat(session: session) {
                    chatRequest = session.isAuthorized ? .activity : .organizeGrant
                }
                .fullScreenCover(item: $chatRequest) { request in
                    photos(presenting: request)
                }
            case .settings:
                NavigationStack {
                    DemoSettings(session: session)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() }
                        }
                }
                .modifier(DemoPresentation(session: session))
            }
        }
        // Keep System live and update presentations that are already on screen.
        .transformEnvironment(\.colorScheme) { [appearance = session.appearance] scheme in
            switch appearance {
            case "Light": scheme = .light
            case "Dark": scheme = .dark
            default: break
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { DemoRuntime.shared.becameActive() }
            if phase == .background { DemoRuntime.shared.enteredBackground() }
        }
        .onChange(of: session.appearance) { DemoRuntime.shared.saveAppearance() }
        .onOpenURL { url in
            guard url.scheme == "agentsurface", url.host == "activity",
                  UUID(uuidString: url.lastPathComponent) == session.grantID else { return }
            if app == nil {
                app = .access
            } else if app == .skydive && chatRequest == nil {
                chatRequest = .activity
            } else {
                session.sheet = session.grant == nil ? .grant : .activity
            }
        }
    }

    private func photos(presenting request: DemoSheet? = nil) -> some View {
        PhotosScreen(session: session)
            .modifier(DemoPresentation(session: session))
            .task {
                if let request { session.sheet = request }
            }
    }
}

/// Only the foreground app presents session sheets and alerts.
struct DemoPresentation: ViewModifier {
    @Bindable var session: DemoSession
    var isActive = true

    private var presentedSheet: Binding<DemoSheet?> {
        Binding(get: { isActive ? session.sheet : nil }, set: {
            if isActive { session.sheet = $0 }
        })
    }

    func body(content: Content) -> some View {
        content
        .sheet(item: presentedSheet) { sheet in
            switch sheet {
            case .grant: GrantFlow(session: session)
            case .organizeGrant: GrantFlow(session: session, proposal: .todaysOrganization)
            case .activity: ActivitySheet(session: session)
            case .approval: ApprovalSheet(session: session)
            case .about: NavigationStack { AboutDemo() }
            case .history: ActivityLogSheet(session: session)
            case .trash: RecentlyDeletedSheet(session: session)
            }
        }
        .alert("Photos", isPresented: Binding(get: { isActive && session.notice != nil }, set: {
            if isActive && !$0 { session.notice = nil }
        })) {
            Button("OK", role: .cancel) { session.notice = nil }
        } message: {
            Text(session.notice ?? "")
        }
    }
}

struct AgentMark: View {
    var size: CGFloat = 42
    var body: some View {
        Image(systemName: "asterisk")
            .font(.system(size: size * 0.57, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(.black, in: .rect(cornerRadius: size * 0.25))
            .accessibilityHidden(true)
    }
}

struct PassportHeader: View {
    var compact = false
    var body: some View {
        HStack(spacing: 12) {
            AgentMark(size: compact ? 36 : 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("Skydive").font(compact ? .headline : .title3.bold())
                Text("Local demo · ASP").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "checkmark.seal")
                .font(.title3)
                .foregroundStyle(.blue)
                .accessibilityLabel("Demo agent identity")
        }
    }
}

struct SheetCloseButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button("Close", systemImage: "xmark", role: .cancel) { dismiss() }
            .labelStyle(.iconOnly)
    }
}

struct PrimaryAction: View {
    let title: LocalizedStringResource
    var destructive = false
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.headline).frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .tint(destructive ? .red : .blue)
        .controlSize(.large)
        .disabled(disabled)
    }
}

struct PhotosIcon: View {
    var size: CGFloat = 62
    private let petals: [Color] = [.red, .orange, .yellow, .green, .mint, .blue, .purple, .pink]
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23).fill(.white)
            ForEach(Array(petals.enumerated()), id: \.offset) { index, color in
                Ellipse().fill(color.opacity(0.8))
                    .frame(width: size * 0.24, height: size * 0.38)
                    .offset(y: -size * 0.17)
                    .rotationEffect(.degrees(Double(index) * 45))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct DemoSettings: View {
    @Bindable var session: DemoSession
    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: "square.stack.3d.up.fill").font(.largeTitle).foregroundStyle(.blue)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Agent Surface").font(.headline)
                        Text("An interactive design concept").font(.subheadline).foregroundStyle(.secondary)
                    }
                }.padding(.vertical, 8)
            }
            Section("Appearance") {
                Picker("Appearance", selection: $session.appearance) {
                    Text("System").tag("System")
                    Text("Light").tag("Light")
                    Text("Dark").tag("Dark")
                }.pickerStyle(.segmented)
            }
            Section("Agent access") {
                Button { session.sheet = session.isAuthorized ? .activity : .grant } label: {
                    Label("Skydive", systemImage: "checkmark.shield")
                }
                .accessibilityIdentifier("settings.agentAccess")
            }
            Section {
                NavigationLink("About this concept") { AboutDemo() }
            }
        }
        .navigationTitle("Settings")
        .safeAreaInset(edge: .bottom) {
            ResetDemoButton { session.reset() }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
    }
}

private struct ResetDemoButton: View {
    let reset: () -> Void
    @State private var confirmReset = false

    var body: some View {
        Button(role: .destructive) { confirmReset = true } label: {
            Label("Reset Demo", systemImage: "arrow.counterclockwise")
                .font(.headline)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .accessibilityIdentifier("settings.reset")
        .confirmationDialog("Start again?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset Demo", role: .destructive, action: reset)
                .accessibilityIdentifier("settings.confirmReset")
        } message: { Text("Restore the sample photos and clear all demo access and activity.") }
    }
}

struct AboutDemo: View {
    var body: some View {
        List {
            Section {
                Text("What if agents had native permissions?").font(.title2.bold())
                Text("Explore a home screen, a sample photo library and a complete Agent Grant journey. Everything happens inside this app.")
            }
            Section("An executing protocol demo") {
                Text("Skydive and Photos use bundled sample data. Agent Grants are issued and enforced locally; each completed agent action has linked runtime and Photos receipts. Open Agent Access → Protocol Details to inspect or export them.")
                Text("The local issuer, runtime and Photos share one app process. This demonstrates selected ASP contracts, not remote-agent isolation or full protocol conformance. Receipts are unsigned. The local agent identity is not verified by Apple or OpenAI.")
                Text("The app never requests access to your photos, contacts or accounts. Changes affect only its bundled sample library. The demo keeps its state between launches; Reset Demo restores the samples and clears access and activity.")
            }
            Section("Photography") {
                Text("Six landscape photographs from Unsplash, distributed under the Unsplash License. Full source URLs are included in the project’s ASSETS.md.")
                Link("Unsplash License", destination: URL(string: "https://unsplash.com/license")!)
            }
            Section {
                Link("Agent Surface Protocol", destination: URL(string: "https://github.com/0al-spec/agent-surface")!)
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
