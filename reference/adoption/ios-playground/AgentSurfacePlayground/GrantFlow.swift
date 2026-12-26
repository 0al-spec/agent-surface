import SwiftUI

private enum GrantStep { case overview, permissions, scope }

struct GrantFlow: View {
    let session: DemoSession
    @State private var draft: GrantDraft
    @State private var scopeDraft: PhotoScope
    @State private var step = GrantStep.overview
    @State private var detent = PresentationDetent.height(620)
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: DemoSession) {
        self.session = session
        let initial = session.grant ?? GrantDraft()
        _draft = State(initialValue: initial)
        _scopeDraft = State(initialValue: initial.scope)
    }

    var body: some View {
        VStack(spacing: 0) {
            chrome
            PassportHeader(compact: true)
                .padding(12)
                .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22))
                .padding(.horizontal, 22).padding(.bottom, 12)
                .accessibilityIdentifier("grant.passport")
            VStack(spacing: 6) {
                Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    .frame(minHeight: 36)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 22).padding(.bottom, 12)
            .contentTransition(.opacity)
            ZStack(alignment: .top) {
                ScrollView {
                    stepContent
                        .padding(.horizontal, 22).padding(.bottom, 16)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(step)
                .transition(.opacity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
            footer
        }
        .frame(maxWidth: 560).frame(maxWidth: .infinity)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(620), .height(760)], selection: $detent)
        .presentationContentInteraction(.scrolls)
        .presentationBackground(.regularMaterial)
        .presentationCornerRadius(38)
        .presentationDragIndicator(.visible)
        .onAppear { updateDetent() }
        .onChange(of: dynamicTypeSize) { updateDetent() }
    }

    private var chrome: some View {
        HStack {
            Button("Back", systemImage: "chevron.left", action: back)
                .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
                .opacity(step == .overview ? 0 : 1)
                .disabled(step == .overview)
                .accessibilityHidden(step == .overview)
                .accessibilityIdentifier("grant.back")
            Spacer()
            Button("Close", systemImage: "xmark", role: .cancel) { dismiss() }
                .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
                .accessibilityIdentifier("grant.close")
        }
        .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 8)
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case .overview:
            QuickGrant(draft: $draft)
        case .permissions:
            PermissionEditor(draft: $draft, count: session.matching(draft.scope).count) {
                scopeDraft = draft.scope
                go(to: .scope)
            }
        case .scope:
            ScopeEditor(scope: $scopeDraft, photos: session.photos)
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            PrimaryAction(title: primaryTitle, disabled: primaryDisabled, action: proceed)
                .accessibilityIdentifier("grant.primary")
            Button(step == .overview ? "Don't Allow" : "Cancel", role: .cancel) {
                if step == .scope { back() } else { dismiss() }
            }
            .font(.subheadline).foregroundStyle(.secondary)
        }
        .contentTransition(.opacity)
        .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var title: LocalizedStringResource {
        switch step {
        case .overview: "Allow access to Photos?"
        case .permissions: "Permissions"
        case .scope: "Photo Scope"
        }
    }

    private var subtitle: LocalizedStringResource {
        switch step {
        case .overview: "Choose what Skydive can do on your behalf."
        case .permissions: "Choose what requires your approval."
        case .scope: "Choose which photos Skydive can access."
        }
    }

    private var primaryTitle: LocalizedStringResource {
        switch step {
        case .overview: "Continue"
        case .permissions: "Allow Access"
        case .scope: "Apply Scope"
        }
    }

    private var primaryDisabled: Bool {
        switch step {
        case .overview: false
        case .permissions: session.matching(draft.scope).isEmpty
        case .scope: session.matching(scopeDraft).isEmpty
        }
    }

    private func proceed() {
        switch step {
        case .overview: go(to: .permissions)
        case .permissions: session.issue(draft)
        case .scope:
            draft.scope = scopeDraft
            go(to: .permissions)
        }
    }

    private func back() {
        switch step {
        case .overview: break
        case .permissions: go(to: .overview)
        case .scope: go(to: .permissions) // Discard unapplied scope edits.
        }
    }

    private func go(to next: GrantStep) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            step = next
            updateDetent()
        }
    }

    private func updateDetent() {
        detent = dynamicTypeSize.isAccessibilitySize ? .large : .height(step == .overview ? 620 : 760)
    }
}

struct QuickGrant: View {
    @Binding var draft: GrantDraft

    var body: some View {
        VStack(spacing: 16) {
            PresetGrid(draft: $draft)
            VStack(alignment: .leading, spacing: 8) {
                Text("Duration").font(.headline)
                Picker("Duration", selection: $draft.duration) {
                    ForEach(GrantDuration.allCases) { duration in Text(duration.title).tag(duration) }
                }.pickerStyle(.segmented)
            }
        }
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
    let openScope: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GrantGroup {
                ForEach(PhotoAction.allCases) { action in
                    PermissionRow(action: action, rule: $draft[rule: action])
                        .frame(minHeight: 48).padding(.horizontal, 14)
                    if action != PhotoAction.allCases.last { Divider().padding(.leading, 46) }
                }
            }
            Text("Ask requires your confirmation. Photos can only be moved to Recently Deleted, never permanently erased. Agent actions are recorded in Activity Log.")
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            GrantGroup {
                Button(action: openScope) {
                    HStack(spacing: 10) {
                        Label("Photo Scope", systemImage: "photo.on.rectangle")
                        Spacer(minLength: 4)
                        Text("\(count) items").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .font(.subheadline).frame(minHeight: 48).contentShape(Rectangle())
                    .padding(.horizontal, 14)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("permissions.scope")
                Divider().padding(.leading, 14)
                LabeledContent("Duration") { Text(draft.duration.title).foregroundStyle(.secondary) }
                    .font(.subheadline).frame(minHeight: 44).padding(.horizontal, 14)
            }
            Text(draft.scope.summary).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }
}

struct GrantGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0, content: content)
            .padding(.vertical, 4)
            .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22))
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

    var body: some View {
        let matches = photos.filter { scope.contains($0) }
        VStack(alignment: .leading, spacing: 16) {
            GrantGroup {
                LabeledContent {
                    Picker("Album", selection: $scope.album) {
                        ForEach(ScopeAlbum.allCases) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().pickerStyle(.menu)
                } label: { Label("Album", systemImage: "folder") }
                .frame(minHeight: 48).padding(.horizontal, 14)
                Divider().padding(.leading, 46)
                LabeledContent {
                    Picker("Date taken", selection: $scope.date) {
                        ForEach(ScopeDate.allCases) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().pickerStyle(.menu).accessibilityIdentifier("scope.date")
                } label: { Label("Date taken", systemImage: "calendar") }
                .frame(minHeight: 48).padding(.horizontal, 14)
                Divider().padding(.leading, 46)
                LabeledContent {
                    Picker("Media type", selection: $scope.media) {
                        ForEach(ScopeMedia.allCases) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().pickerStyle(.menu)
                } label: { Label("Media type", systemImage: "photo") }
                .frame(minHeight: 48).padding(.horizontal, 14)
                Divider().padding(.leading, 46)
                Group {
                    if scope.favoritesOnly {
                        Toggle("Favorites only", isOn: $scope.favoritesOnly)
                    } else {
                        Button("Add Favorites Filter", systemImage: "plus.circle") { scope.favoritesOnly = true }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(.horizontal, 14)
            }
            GrantGroup { ScopePreview(photos: matches).padding(14) }
            Text("Match all conditions.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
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
