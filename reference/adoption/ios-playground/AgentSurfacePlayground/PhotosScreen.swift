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
                        ? "\(photos.count) items" : "\(String(localized: filter.title)) · \(photos.count)"))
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
                            Text(filter.title).tag(filter)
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
    let detail: LocalizedStringResource
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        let screen = content.navigationTitle(Text(title))
        if typeSize > .large {
            screen.navigationSubtitle(Text(detail)).toolbarTitleDisplayMode(.inlineLarge)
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

private enum LibraryFilter: CaseIterable {
    case all, favorites, videos

    var title: LocalizedStringResource {
        switch self { case .all: "All"; case .favorites: "Favorites"; case .videos: "Videos" }
    }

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
        let picks = String(localized: "Skydive Picks").localizedCaseInsensitiveContains(term) ? session.organizedPhotos : []
        let matches = session.photos.filter {
            term.isEmpty || $0.displayName.localizedCaseInsensitiveContains(term)
                || String(localized: $0.album.title).localizedCaseInsensitiveContains(term)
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
                .accessibilityLabel("\(photo.displayName), photo \(photo.id + 1)")
                .accessibilityIdentifier("\(identifierPrefix).\(photo.id)")
            }
        }
    }
}

/// One rendering path for a library image, from stacked thumbnails to full screen.
struct PhotoArtwork: View {
    let photo: DemoPhoto
    var contentMode: ContentMode = .fill

    var body: some View {
        if photo.isMortgageStatement {
            MortgageStatement()
                .aspectRatio(1, contentMode: contentMode)
                .accessibilityLabel("Sample mortgage statement, $1,840 due")
        } else {
            Image(photo.asset).resizable().aspectRatio(contentMode: contentMode)
        }
    }
}

private struct MortgageStatement: View {
    private let ink = Color(red: 0.09, green: 0.13, blue: 0.28)
    private let blue = Color(red: 0.19, green: 0.33, blue: 0.85)

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(colors: [Color(red: 0.81, green: 0.89, blue: 1),
                                        Color(red: 0.44, green: 0.55, blue: 0.98)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: side * 0.035) {
                    Image(systemName: "house.fill")
                        .font(.system(size: side * 0.22, weight: .medium))
                        .foregroundStyle(blue.gradient)
                    Text("Mortgage")
                        .font(.system(size: side * 0.122, weight: .bold, design: .rounded))
                    Rectangle().fill(ink.opacity(0.16))
                        .frame(width: side * 0.54, height: max(0.5, side * 0.006))
                    VStack(spacing: side * 0.008) {
                        Text("AMOUNT DUE")
                            .font(.system(size: side * 0.045, weight: .semibold))
                            .tracking(side * 0.005)
                            .foregroundStyle(ink.opacity(0.65))
                        Text(1840, format: .currency(code: "USD"))
                            .font(.system(size: side * 0.098, weight: .bold, design: .rounded))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(ink)
                .frame(width: side * 0.71, height: side * 0.8)
                .background(.white, in: .rect(cornerRadius: side * 0.065))
                .compositingGroup()
                .shadow(color: ink.opacity(0.24), radius: side * 0.035, y: side * 0.023)
            }
        }
        .accessibilityElement(children: .ignore)
    }
}

struct PhotoTile: View {
    let photo: DemoPhoto
    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                PhotoArtwork(photo: photo)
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
                        CollectionTile(title: "Recently Deleted", photo: nil, symbol: "trash")
                    }
                    Button { session.sheet = .history } label: {
                        CollectionTile(title: "Activity Log", photo: nil, symbol: "clock.arrow.circlepath")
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

    private func album(_ title: LocalizedStringResource, cover: String, large: Bool = false,
                       photos: @escaping () -> [DemoPhoto]) -> some View {
        let preview = photos()
        return NavigationLink {
            let current = photos()
            ScrollView { PhotoGrid(photos: current, selection: $selection) }
                .navigationTitle(Text(title))
                .navigationSubtitle("\(current.count) items")
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            CollectionTile(title: title, photo: preview.first { !$0.isMortgageStatement && $0.asset == cover } ?? preview.first,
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
    let title: LocalizedStringResource
    let photo: DemoPhoto?
    var symbol = "photo"
    var large = false

    var body: some View {
        Color(uiColor: .secondarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let photo {
                    PhotoArtwork(photo: photo)
                } else {
                    Image(systemName: symbol).font(.title).offset(y: -10)
                }
            }
            .overlay {
                if photo != nil {
                    LinearGradient(colors: [.clear, .black.opacity(0.65)],
                                   startPoint: .center, endPoint: .bottom)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(title)
                    .font(large ? .title2.bold() : .caption.weight(.medium))
                    .foregroundStyle(photo == nil ? Color.primary : .white)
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
                PhotoArtwork(photo: photo, contentMode: .fit)
            }
            .navigationTitle(photo.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { SheetCloseButton() }
                ToolbarItem(placement: .bottomBar) {
                    Label(String(localized: photo.album.title), systemImage: "folder")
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
