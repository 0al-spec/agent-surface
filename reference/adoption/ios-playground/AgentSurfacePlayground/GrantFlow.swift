import SwiftUI

enum GrantRoute: Hashable { case permissions, scope }

struct GrantFlow: View {
    let session: DemoSession
    @State private var draft: GrantDraft
    @State private var route: [GrantRoute] = []
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(session: DemoSession) {
        self.session = session
        _draft = State(initialValue: session.grant ?? GrantDraft())
    }

    var body: some View {
        NavigationStack(path: $route) {
            QuickGrant(draft: $draft) { route.append(.permissions) }
                .navigationDestination(for: GrantRoute.self) { route in
                    switch route {
                    case .permissions:
                        PermissionEditor(draft: $draft, count: session.matching(draft.scope).count) {
                            session.issue(draft)
                        }
                    case .scope:
                        ScopeEditor(scope: $draft.scope, photos: session.photos)
                    }
                }
                .toolbar { ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() } }
        }
        .presentationDetents(route.isEmpty && !dynamicTypeSize.isAccessibilitySize ? [.height(620)] : [.large])
        .presentationBackground(.regularMaterial)
        .presentationCornerRadius(38)
        .presentationDragIndicator(.visible)
    }
}

struct QuickGrant: View {
    @Binding var draft: GrantDraft
    let next: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 15) {
                PassportHeader(compact: true).padding(12)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22))
                VStack(spacing: 9) {
                    Text("Allow access to Photos?").font(.title2.bold())
                    Text("Choose what Skydive can do on your behalf.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                PresetGrid(draft: $draft)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Duration").font(.headline)
                    Picker("Duration", selection: $draft.duration) {
                        ForEach(GrantDuration.allCases) { duration in Text(duration.title).tag(duration) }
                    }.pickerStyle(.segmented)
                }
            }
            .padding(.horizontal, 22).padding(.top, 4).padding(.bottom, 16)
            .frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                PrimaryAction(title: "Continue", action: next)
                Button("Don't Allow", role: .cancel) { dismiss() }
                    .font(.subheadline).foregroundStyle(.secondary).padding(.bottom, 4)
            }.padding(.horizontal, 22).padding(.top, 8)
                .background(.bar)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PresetGrid: View {
    @Binding var draft: GrantDraft
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(GrantPreset.allCases) { preset in
                PresetButton(preset: preset, selected: draft.preset == preset) { draft.select(preset) }
            }
        }
    }
}

struct PresetButton: View {
    let preset: GrantPreset
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: preset.symbol).font(.title3)
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").font(.subheadline).opacity(selected ? 1 : 0)
                }
                .foregroundStyle(selected ? .blue : .secondary)
                Text(preset.title).font(.headline).foregroundStyle(.primary)
                Text(preset.detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .padding(12)
            .background(selected ? Color.blue.opacity(0.1) : Color.secondary.opacity(0.08), in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(selected ? Color.blue : .clear, lineWidth: 2) }
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("preset.\(preset.rawValue)")
    }
}

struct PermissionEditor: View {
    @Binding var draft: GrantDraft
    let count: Int
    let issue: () -> Void

    var body: some View {
        Form {
            Section { PassportHeader(compact: true) }
            Section {
                ForEach(PhotoAction.allCases) { action in
                    PermissionRow(action: action, rule: $draft[rule: action])
                }
            } header: {
                Text("Choose what requires your approval")
            } footer: {
                Text("Ask requires your confirmation. Photos can only be moved to Recently Deleted, never permanently erased. Agent actions are recorded in Activity Log.")
            }
            Section {
                NavigationLink(value: GrantRoute.scope) {
                    HStack {
                        Label("Photo Scope", systemImage: "photo.on.rectangle")
                        Spacer()
                        Text("\(count) items").foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("permissions.scope")
                LabeledContent("Duration") { Text(draft.duration.title).foregroundStyle(.secondary) }
            } footer: {
                Text(draft.scope.summary)
            }
        }
        .navigationTitle("Permissions")
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom) {
            PrimaryAction(title: "Allow Access", disabled: count == 0, action: issue)
                .padding(.horizontal, 20).padding(.vertical, 12).background(.bar)
        }
    }
}

struct PermissionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let action: PhotoAction
    @Binding var rule: AccessRule
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Label { Text(action.title) } icon: { Image(systemName: action.symbol) }
                    RulePicker(action: action, rule: $rule)
                }
            } else {
                HStack(spacing: 12) {
                    Label { Text(action.title).font(.subheadline) } icon: {
                        Image(systemName: action.symbol).frame(width: 20)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    RulePicker(action: action, rule: $rule).frame(width: 166)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
    }
}

struct RulePicker: View {
    let action: PhotoAction
    @Binding var rule: AccessRule
    var body: some View {
        Picker(selection: $rule) {
            ForEach(AccessRule.allCases) { option in Text(option.title).tag(option) }
        } label: { Text(action.title) }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("permission.\(action.rawValue)")
    }
}

struct ScopeEditor: View {
    @Binding var scope: PhotoScope
    let photos: [DemoPhoto]
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PhotoScope

    init(scope: Binding<PhotoScope>, photos: [DemoPhoto]) {
        _scope = scope
        self.photos = photos
        _draft = State(initialValue: scope.wrappedValue)
    }

    var body: some View {
        let matches = photos.filter { draft.contains($0) }
        Form {
            Section { PassportHeader(compact: true) }
            Section {
                Picker(selection: $draft.album) {
                    ForEach(ScopeAlbum.allCases) { Text($0.rawValue).tag($0) }
                } label: { Label("Album", systemImage: "folder") }
                Picker(selection: $draft.date) {
                    ForEach(ScopeDate.allCases) { Text($0.rawValue).tag($0) }
                } label: { Label("Date taken", systemImage: "calendar") }
                .accessibilityIdentifier("scope.date")
                Picker(selection: $draft.media) {
                    ForEach(ScopeMedia.allCases) { Text($0.rawValue).tag($0) }
                } label: { Label("Media type", systemImage: "photo") }
                if draft.favoritesOnly {
                    Toggle("Favorites only", isOn: $draft.favoritesOnly)
                } else {
                    Button("Add Favorites Filter", systemImage: "plus.circle") { draft.favoritesOnly = true }
                }
            } header: { Text("Choose which photos Skydive can access") }
            Section {
                ScopePreview(photos: matches)
            } footer: { Text("Match all conditions.") }
        }
        .navigationTitle("Photo Scope")
        .safeAreaInset(edge: .bottom) {
            PrimaryAction(title: "Apply Scope", disabled: matches.isEmpty) { scope = draft; dismiss() }
                .padding(.horizontal, 20).padding(.vertical, 12).background(.bar)
        }
    }
}

struct ScopePreview: View {
    let photos: [DemoPhoto]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(photos.count) matching items").font(.title3.bold()).contentTransition(.numericText())
            if photos.isEmpty {
                Text("Try a different album or filter.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 5) {
                    ForEach(Array(photos.prefix(4))) { photo in
                        PhotoTile(photo: photo).clipShape(.rect(cornerRadius: 9))
                    }
                }
            }
        }.padding(.vertical, 5)
    }
}
