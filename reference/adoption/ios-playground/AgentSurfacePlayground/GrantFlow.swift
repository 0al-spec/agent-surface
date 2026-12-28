import SwiftUI

private enum GrantStep { case overview, permissions, presets, scope }

struct GrantFlow: View {
    let session: DemoSession
    @State private var draft: GrantDraft
    @State private var scopeDraft: PhotoScope
    @State private var step = GrantStep.overview
    // Leave room for a two-line title and longer explanations in Russian.
    private static let summaryHeight: CGFloat = Bundle.main.preferredLocalizations.first == "ru" ? 580 : 520
    private static let summaryDetent = PresentationDetent.height(summaryHeight)
    private static let detailsDetent = PresentationDetent.height(summaryHeight + 60)
    @State private var detent = summaryDetent
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: DemoSession, proposal: GrantDraft? = nil) {
        self.session = session
        let initial = proposal ?? (session.isAuthorized ? session.grant : nil) ?? GrantDraft()
        _draft = State(initialValue: initial)
        _scopeDraft = State(initialValue: initial.scope)
    }

    var body: some View {
        let photos = session.matching(draft.scope)
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 18) {
                    GrantHeading(step: step, draft: draft)
                    switch step {
                    case .overview:
                        GrantSummary(draft: $draft, photos: photos) {
                            scopeDraft = draft.scope
                            go(to: .scope)
                        } editPermissions: {
                            go(to: .permissions)
                        }
                    case .permissions:
                        PermissionEditor(draft: $draft) { go(to: .presets) }
                    case .presets:
                        PresetList(selection: draft.preset) { preset in
                            draft.select(preset)
                            proceed()
                        }
                    case .scope:
                        ScopeEditor(scope: $scopeDraft, photos: session.photos)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 28).padding(.bottom, 12)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .id(step)
            .transition(.opacity)
            footer
        }
        .frame(maxWidth: 560).frame(maxWidth: .infinity)
        .presentationDetents(dynamicTypeSize > .large ? [.large] : [Self.summaryDetent, Self.detailsDetent, .height(740)], selection: $detent)
        .presentationContentInteraction(.scrolls)
        .presentationBackground(.regularMaterial)
        .presentationCornerRadius(42)
        .presentationDragIndicator(.visible)
        .onAppear { updateDetent() }
        .onChange(of: dynamicTypeSize) { updateDetent() }
    }

    private var footer: some View {
        let backStep: GrantStep? = switch step {
        case .presets: .permissions
        case .scope: .overview
        case .permissions, .overview: nil
        }
        return VStack(spacing: 2) {
            if step == .overview {
                Label("On this device · No uploads in this demo", systemImage: "iphone")
                    .font(.footnote).foregroundStyle(.secondary)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("grant.processing")
            }
            if let primaryTitle {
                PrimaryAction(title: primaryTitle, disabled: primaryDisabled, action: proceed)
                    .accessibilityIdentifier("grant.primary")
            }
            HStack {
                if let backStep {
                    Button { go(to: backStep) } label: {
                        Label("Back", systemImage: "chevron.left")
                            .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("grant.back")
                }
                Spacer(minLength: 12)
                Button(role: .cancel, action: { dismiss() }) {
                    Text("Don't Allow").frame(minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("grant.deny")
                if backStep == nil { Spacer(minLength: 12) }
            }
            .font(.subheadline).foregroundStyle(.secondary)
            .buttonStyle(.plain)
        }
        .contentTransition(.opacity)
        .padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 6)
    }

    private var primaryTitle: LocalizedStringResource? {
        switch step {
        case .overview:
            let photos = session.matching(draft.scope)
            if photos.contains(where: \.isVideo) {
                return "Allow \(photos.count) Items"
            }
            return "Allow \(photos.count) Photos"
        case .permissions: return "Done"
        case .presets: return nil
        case .scope: return "Apply Scope"
        }
    }

    private var primaryDisabled: Bool {
        switch step {
        case .overview: session.matching(draft.scope).isEmpty || !PhotoAction.allCases.contains { draft[rule: $0] != .deny }
        case .permissions, .presets: false
        case .scope: session.matching(scopeDraft).isEmpty
        }
    }

    private func proceed() {
        switch step {
        case .overview: session.issue(draft)
        case .permissions: go(to: .overview)
        case .presets: go(to: .permissions)
        case .scope:
            draft.scope = scopeDraft
            go(to: .overview)
        }
    }

    private func go(to next: GrantStep) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            step = next
            updateDetent()
        }
    }

    private func updateDetent() {
        if dynamicTypeSize > .large { detent = .large; return }
        switch step {
        case .overview: detent = draft.preset == .custom ? Self.detailsDetent : Self.summaryDetent
        case .permissions: detent = Self.detailsDetent
        case .presets: detent = Self.summaryDetent
        case .scope: detent = .height(740)
        }
    }

}

private struct GrantHeading: View {
    let step: GrantStep
    let draft: GrantDraft

    var body: some View {
        VStack(spacing: 8) {
            if step == .overview {
                AgentMark(size: 68)
                    .overlay(alignment: .bottomTrailing) {
                        PhotosIcon(size: 30).shadow(color: .black.opacity(0.12), radius: 3, y: 1)
                            .offset(x: 7, y: 4)
                    }
                    .padding(.bottom, 10)
                    .accessibilityIdentifier("grant.passport")
            }
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
    }

    private var title: LocalizedStringResource {
        switch step {
        case .overview:
            switch draft.preset {
            case .organize: "Let Skydive organize photos?"
            case .readOnly: "Let Skydive view photos?"
            case .fullAccess: "Give Skydive full access?"
            case .custom: "Allow Skydive access?"
            }
        case .permissions: "Permissions"
        case .presets: "Choose a preset"
        case .scope: "Photo Scope"
        }
    }

    private var subtitle: LocalizedStringResource {
        switch step {
        case .overview:
            switch draft.preset {
            case .readOnly: return "Skydive can view the selection. Your photos and albums stay unchanged."
            case .organize: return "Skydive can view photos and add them to Skydive Picks. It must ask before moving any to Trash."
            case .fullAccess: return "Skydive can use all actions on this selection, including moving items to Trash without asking."
            case .custom:
                let allowed = names(for: .allow)
                let asks = names(for: .ask)
                if allowed.isEmpty && asks.isEmpty { return "Choose at least one action in Permissions." }
                if allowed.isEmpty { return "Ask first · \(asks)" }
                if asks.isEmpty { return "Allow · \(allowed)" }
                return "Allow · \(allowed)\nAsk first · \(asks)"
            }
        case .permissions: return "Choose when Skydive needs your approval."
        case .presets: return "Choose what Skydive can do with your selection."
        case .scope: return "Skydive can access only the items you select."
        }
    }

    private func names(for rule: AccessRule) -> String {
        PhotoAction.allCases.filter { draft[rule: $0] == rule }
            .map { String(localized: $0.title) }.formatted(.list(type: .and))
    }
}

private struct GrantSummary: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var draft: GrantDraft
    let photos: [DemoPhoto]
    let openScope: () -> Void
    let editPermissions: () -> Void

    var body: some View {
        GrantGroup {
            Button(action: openScope) {
                HStack(spacing: 12) {
                    if photos.isEmpty {
                        Image(systemName: "photo").frame(width: 36)
                    } else {
                        SelectionThumbnails(photos: photos)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(draft.scope.album == .all ? String(localized: draft.scope.date.title) : draft.scope.summary)
                            .font(.body.weight(.medium))
                        Text(countLabel).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    DisclosureArrow()
                }
                .padding(.vertical, 8).contentShape(Rectangle())
            }
            .accessibilityIdentifier("permissions.scope")
            Divider()
            Button(action: editPermissions) {
                HStack {
                    Text("Permissions")
                    Spacer(minLength: 4)
                    Text(draft.preset.title).foregroundStyle(draft.preset == .fullAccess ? Color.orange : .secondary)
                    DisclosureArrow()
                }
                .frame(minHeight: 46).contentShape(Rectangle())
            }
            .accessibilityIdentifier("grant.permissions")
            Divider()
            LabeledContent("Duration") {
                Picker("Duration", selection: $draft.duration) {
                    Text("Session · up to 1 hr").tag(GrantDuration.session)
                    Text("1 Hour").tag(GrantDuration.hour)
                    Text("Until Midnight").tag(GrantDuration.today)
                }
                .labelsHidden().pickerStyle(.menu)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                .accessibilityIdentifier("grant.duration")
            }
            .frame(minHeight: 46)
        }
        .buttonStyle(.plain)
    }

    private var countLabel: LocalizedStringResource {
        if photos.contains(where: \.isVideo) {
            return "\(photos.count) items selected"
        }
        return "\(photos.count) photos selected"
    }
}

struct SelectionThumbnails: View {
    let photos: [DemoPhoto]

    var body: some View {
        let preview = Array(photos.prefix(3))
        HStack(spacing: -20) {
            ForEach(preview) { photo in
                PhotoArtwork(photo: photo)
                    .frame(width: 34, height: 38)
                    .clipShape(.rect(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.85), lineWidth: 1) }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct DisclosureArrow: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
    }
}

private struct PresetList: View {
    let selection: GrantPreset
    let select: (GrantPreset) -> Void

    var body: some View {
        GrantGroup {
            ForEach(GrantPreset.allCases) { preset in
                let elevated = preset == .fullAccess
                Button {
                    select(preset)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: preset.symbol).font(.title3).frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title).font(.body.weight(.medium))
                            Text(preset.detail).font(.subheadline)
                                .foregroundStyle(elevated ? Color.orange : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark").font(.body.bold())
                            .opacity(selection == preset ? 1 : 0)
                    }
                    .padding(.vertical, 12)
                    .foregroundStyle(elevated ? Color.orange : .primary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == preset ? .isSelected : [])
                .accessibilityIdentifier("preset.\(preset.rawValue)")
                if preset != .custom { Divider().padding(.leading, 38) }
            }
        }
    }
}

private struct PermissionEditor: View {
    @Environment(\.locale) private var locale
    @State private var availableWidth: CGFloat = 0
    // A segmented control gives all three labels the width of the longest one.
    private var pickerWidth: CGFloat { locale.language.languageCode == "ru" ? 234 : 166 }
    @Binding var draft: GrantDraft
    let openPresets: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GrantGroup {
                Button(action: openPresets) {
                    HStack {
                        Text("Preset")
                        Spacer()
                        Text(draft.preset.title).foregroundStyle(draft.preset == .fullAccess ? Color.orange : .secondary)
                        DisclosureArrow()
                    }.frame(minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("permissions.presets")
            }
            GrantGroup {
                ForEach(PhotoAction.allCases) { action in
                    PermissionRow(action: action, rule: $draft[rule: action],
                                  pickerWidth: availableWidth >= pickerWidth + 120 ? pickerWidth : nil)
                        .frame(minHeight: 48)
                    if action != .delete { Divider().padding(.leading, 34) }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width - 28 } action: { availableWidth = $0 }
            Text("Ask requires your confirmation. Trash moves items to Recently Deleted. Photos records actions in Activity Log.")
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }
}

struct GrantGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0, content: content)
            .padding(.vertical, 4).padding(.horizontal, 14)
            .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22))
    }
}

struct PermissionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let action: PhotoAction
    @Binding var rule: AccessRule
    let pickerWidth: CGFloat?

    var body: some View {
        Group {
            if let pickerWidth, dynamicTypeSize <= .large {
                HStack(spacing: 10) {
                    Label { Text(action.title).font(.subheadline) } icon: {
                        Image(systemName: action.symbol).frame(width: 20)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    RulePicker(action: action, rule: $rule).frame(width: pickerWidth)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label { Text(action.title) } icon: { Image(systemName: action.symbol) }
                    RulePicker(action: action, rule: $rule)
                }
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

private struct ScopeEditor: View {
    @Binding var scope: PhotoScope
    let photos: [DemoPhoto]

    var body: some View {
        let candidates = photos.filter(scope.matchesFilters)
        let count = candidates.filter(scope.contains).count
        VStack(alignment: .leading, spacing: 14) {
            GrantGroup {
                LabeledContent {
                    Picker("Album", selection: $scope.album) {
                        ForEach(ScopeAlbum.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().pickerStyle(.menu)
                } label: { Label("Album", systemImage: "folder") }
                .frame(minHeight: 44)
                Divider().padding(.leading, 34)
                LabeledContent {
                    Picker("Date taken", selection: $scope.date) {
                        ForEach(ScopeDate.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().pickerStyle(.menu).accessibilityIdentifier("scope.date")
                } label: { Label("Date taken", systemImage: "calendar") }
                .frame(minHeight: 44)
                Divider().padding(.leading, 34)
                LabeledContent {
                    Picker("Media type", selection: $scope.media) {
                        ForEach(ScopeMedia.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().pickerStyle(.menu)
                } label: { Label("Media type", systemImage: "photo") }
                .frame(minHeight: 44)
                Divider().padding(.leading, 34)
                Toggle(isOn: $scope.favoritesOnly) {
                    Label("Favorites only", systemImage: "heart")
                }.frame(minHeight: 44)
            }
            if candidates.isEmpty {
                ContentUnavailableView("No matches", systemImage: "photo", description: Text("Try a different album or filter."))
            } else {
                VStack(spacing: 3) {
                    HStack {
                        Text("\(count) of \(candidates.count) selected").font(.headline)
                            .contentTransition(.numericText())
                        Spacer(minLength: 4)
                        Button(count == candidates.count ? "Deselect All" : "Select All") {
                            scope.setIncluded(count != candidates.count, ids: Set(candidates.map(\.id)))
                        }
                        .font(.subheadline)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("scope.toggleAll")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 3)], spacing: 3) {
                        ForEach(candidates) { photo in
                            let included = scope.contains(photo)
                            Button {
                                scope.setIncluded(!included, ids: [photo.id])
                            } label: {
                                PhotoTile(photo: photo)
                                    .opacity(included ? 1 : 0.4)
                                    .clipShape(.rect(cornerRadius: 7))
                                    .overlay(alignment: .topTrailing) {
                                        Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                            .font(.title3.weight(.medium))
                                            .symbolRenderingMode(.palette)
                                            .foregroundStyle(.white, Color.blue)
                                            .background(.black.opacity(0.2), in: .circle)
                                            .shadow(radius: 2)
                                            .padding(5)
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(photo.displayName), item \(photo.id + 1)")
                            .accessibilityHint(included ? "Double-tap to exclude" : "Double-tap to include")
                            .accessibilityAddTraits(included ? .isSelected : [])
                            .accessibilityIdentifier("scope.item.\(photo.id)")
                        }
                    }
                }
            }
        }
    }
}
