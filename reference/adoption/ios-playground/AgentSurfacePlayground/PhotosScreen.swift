import SwiftUI

struct PhotosScreen: View {
    let session: DemoSession
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: DemoPhoto?
    @State private var filter = LibraryFilter.all
    @State private var searchText = ""

    var body: some View {
        TabView {
            Tab("Library", systemImage: "photo.on.rectangle") {
                NavigationStack {
                    let photos = session.photos.filter(filter.includes)
                    ScrollView {
                        PhotoGrid(photos: photos, selection: $selectedPhoto)
                    }
                    .overlay {
                        if photos.isEmpty { ContentUnavailableView("No photos", systemImage: "photo") }
                    }
                    .accessibilityIdentifier("photos.library")
                    .modifier(PhotosHeading(title: "Library", detail: filter == .all
                        ? "\(photos.count) items" : "\(filter.rawValue) · \(photos.count)"))
                    .toolbar { controls(showsFilter: true) }
                }
            }
            Tab("Collections", systemImage: "square.stack") {
                NavigationStack {
                    PhotoCollections(session: session, selection: $selectedPhoto)
                        .modifier(PhotosHeading(title: "Collections", detail: "\(session.photos.count) items"))
                        .toolbar { controls() }
                }
            }
            Tab(role: .search) {
                NavigationStack {
                    PhotoSearch(session: session, query: searchText, selection: $selectedPhoto)
                        .navigationTitle("Search")
                        .toolbarTitleDisplayMode(.inlineLarge)
                        .toolbar { controls() }
                }
                .searchable(text: $searchText, prompt: "Photos and albums")
            }
        }
        .tabViewSearchActivation(.searchTabSelection)
        .tabViewBottomAccessory {
            if session.isAuthorized {
                AgentActivityBar(session: session) { session.sheet = .activity }
            } else {
                AgentInvitation { session.sheet = .grant }
            }
        }
        .sheet(item: $selectedPhoto) { photo in
            PhotoDetail(photo: photo)
        }
    }

    @ToolbarContentBuilder
    private func controls(showsFilter: Bool = false) -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                if showsFilter {
                    Picker("Filter library", selection: $filter) {
                        ForEach(LibraryFilter.allCases, id: \.self) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                    Divider()
                }
                Button("Agent Access", systemImage: "checkmark.shield") {
                    session.sheet = session.isAuthorized ? .activity : .grant
                }
                Button("Recently Deleted", systemImage: "trash") { session.sheet = .trash }
                Button("Activity Log", systemImage: "clock.arrow.circlepath") { session.sheet = .history }
                Button("About this concept", systemImage: "info.circle") { session.sheet = .about }
            } label: {
                Image(systemName: showsFilter ? "line.3.horizontal.decrease" : "ellipsis")
                    .foregroundStyle(showsFilter && filter != .all ? Color.accentColor : .primary)
            }
            .accessibilityLabel(showsFilter ? "Filter library and Photos options" : "Photos options")
            .accessibilityIdentifier("photos.options")
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            Button("Close Photos", systemImage: "xmark", role: .cancel) { dismiss() }
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("photos.close")
        }
    }
}

private struct PhotosHeading: ViewModifier {
    let title: LocalizedStringResource
    let detail: String
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        let screen = content.navigationTitle(Text(title))
        if typeSize > .large {
            screen.navigationSubtitle(detail).toolbarTitleDisplayMode(.inlineLarge)
        } else {
            screen
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(title)
                                .font(.largeTitle.bold())
                                .accessibilityAddTraits(.isHeader)
                            Text(detail)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .fixedSize()
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
        }
    }
}

private enum LibraryFilter: String, CaseIterable {
    case all = "All", favorites = "Favorites", videos = "Videos"

    func includes(_ photo: DemoPhoto) -> Bool {
        switch self {
        case .all: true
        case .favorites: photo.isFavorite
        case .videos: photo.isVideo
        }
    }
}

private struct PhotoSearch: View {
    let session: DemoSession
    let query: String
    @Binding var selection: DemoPhoto?

    var body: some View {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let picks = "Skydive Picks".localizedCaseInsensitiveContains(term) ? session.organizedPhotos : []
        let matches = session.photos.filter {
            term.isEmpty || $0.name.localizedCaseInsensitiveContains(term)
                || $0.album.rawValue.localizedCaseInsensitiveContains(term)
                || picks.contains($0)
        }
        ScrollView {
            PhotoGrid(photos: matches, selection: $selection)
        }
        .overlay {
            if matches.isEmpty { ContentUnavailableView.search(text: term) }
        }
    }
}

struct PhotoGrid: View {
    let photos: [DemoPhoto]
    @Binding var selection: DemoPhoto?
    var columns = 3
    var identifierPrefix = "photo"
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: columns), spacing: 2) {
            ForEach(photos) { photo in
                Button { selection = photo } label: {
                    PhotoTile(photo: photo)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(photo.name), photo \(photo.id + 1)")
                .accessibilityIdentifier("\(identifierPrefix).\(photo.id)")
            }
        }
    }
}

struct PhotoTile: View {
    let photo: DemoPhoto
    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(photo.asset).resizable().scaledToFill()
            }
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if photo.isFavorite {
                    Image(systemName: "heart.fill").font(.caption2).foregroundStyle(.white)
                        .shadow(radius: 2).padding(7)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if photo.isVideo {
                    Text("0:12").font(.caption2.monospacedDigit()).foregroundStyle(.white)
                        .shadow(radius: 2).padding(7)
                }
            }
    }
}

struct PhotoCollections: View {
    let session: DemoSession
    @Binding var selection: DemoPhoto?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                CollectionRow(title: "Memories") {
                    album("Today", cover: "Travel1", large: true) { session.photos.filter { $0.hoursAgo < 24 } }
                    album("Weekend escape", cover: "Travel6", large: true) { session.photos.filter { $0.album == .weekends } }
                }
                CollectionRow(title: "Pinned") {
                    album("Favorites", cover: "Travel4") { session.photos.filter(\.isFavorite) }
                    album("Videos", cover: "Travel5") { session.photos.filter(\.isVideo) }
                    Button { session.sheet = .trash } label: {
                        CollectionTile(title: "Recently Deleted", asset: nil, symbol: "trash")
                    }
                    Button { session.sheet = .history } label: {
                        CollectionTile(title: "Activity Log", asset: nil, symbol: "clock.arrow.circlepath")
                    }
                }
                CollectionRow(title: "Albums") {
                    if !session.organizedPhotos.isEmpty {
                        album("Skydive Picks", cover: "Travel2") { session.organizedPhotos }
                    }
                    album("Vacation", cover: "Travel6") { session.photos.filter { $0.album == .vacation } }
                    album("Weekends", cover: "Travel3") { session.photos.filter { $0.album == .weekends } }
                }
            }
            .padding(.bottom, 24)
        }
    }

    private func album(_ title: String, cover: String, large: Bool = false,
                       photos: @escaping () -> [DemoPhoto]) -> some View {
        let preview = photos()
        return NavigationLink {
            let current = photos()
            ScrollView { PhotoGrid(photos: current, selection: $selection) }
                .navigationTitle(title)
                .navigationSubtitle("\(current.count) items")
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            CollectionTile(title: title, asset: preview.first { $0.asset == cover }?.asset ?? preview.first?.asset,
                           large: large)
        }
        .disabled(preview.isEmpty)
    }
}

private struct CollectionRow<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: () -> Content
    @State private var expanded = true

    var body: some View {
        VStack(spacing: 0) {
            Button {
                expanded.toggle()
            } label: {
                HStack {
                    Text(title).font(.title2.bold())
                    Spacer()
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.subheadline.bold())
                        .foregroundStyle(.tint)
                        .frame(width: 26, height: 26)
                        .background(.quaternary, in: .circle)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 20)
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            .accessibilityAddTraits(.isHeader)
            if expanded {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) { content() }
                        .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct CollectionTile: View {
    let title: String
    let asset: String?
    var symbol = "photo"
    var large = false

    var body: some View {
        Color(uiColor: .secondarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let asset {
                    Image(asset).resizable().scaledToFill()
                } else {
                    Image(systemName: symbol).font(.title).offset(y: -10)
                }
            }
            .overlay {
                if asset != nil {
                    LinearGradient(colors: [.clear, .black.opacity(0.65)],
                                   startPoint: .center, endPoint: .bottom)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(title)
                    .font(large ? .title2.bold() : .caption.weight(.medium))
                    .foregroundStyle(asset == nil ? Color.primary : .white)
                    .multilineTextAlignment(.leading)
                    .padding(large ? 18 : 10)
            }
            .clipShape(.rect(cornerRadius: large ? 30 : 16))
            .containerRelativeFrame(.horizontal, count: 3, span: large ? 2 : 1, spacing: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
    }
}

struct PhotoDetail: View {
    let photo: DemoPhoto
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                Image(photo.asset).resizable().scaledToFit()
            }
            .navigationTitle(photo.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() }
                ToolbarItem(placement: .bottomBar) {
                    Label(photo.album.rawValue, systemImage: "folder")
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

private struct AgentInvitation: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                AgentMark(size: 29)
                Text("Let Skydive help with Photos")
                    .font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
            }
            .padding(.horizontal, 17).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("photos.agentAccess")
    }
}
