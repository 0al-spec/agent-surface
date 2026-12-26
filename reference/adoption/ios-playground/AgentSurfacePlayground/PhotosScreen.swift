import SwiftUI

struct PhotosScreen: View {
    let session: DemoSession
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 0
    @State private var selectedPhoto: DemoPhoto?

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Library", systemImage: "photo.on.rectangle", value: 0) {
                PhotoLibrary(session: session, selection: $selectedPhoto)
            }
            Tab("Collections", systemImage: "square.stack", value: 1) {
                PhotoCollections(session: session, selection: $selectedPhoto)
            }
        }
        .tabViewBottomAccessory {
            AgentAccessory(session: session)
        }
        .modifier(InAppActivityOverlay(session: session))
        .navigationTitle(selectedTab == 0 ? "Library" : "Collections")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Agent Access", systemImage: "checkmark.shield") {
                        session.sheet = session.isAuthorized ? .activity : .grant
                    }
                    Button("Recently Deleted", systemImage: "trash") { session.sheet = .trash }
                    Button("Activity Log", systemImage: "clock.arrow.circlepath") { session.sheet = .history }
                    Button("About this concept", systemImage: "info.circle") { session.sheet = .about }
                } label: { Image(systemName: "ellipsis") }
                .accessibilityLabel("Photos options")
                .accessibilityIdentifier("photos.options")
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button("Close Photos", systemImage: "xmark", role: .cancel) { dismiss() }
                    .labelStyle(.iconOnly)
                    .accessibilityIdentifier("photos.close")
            }
        }
        .sheet(item: $selectedPhoto) { photo in
            PhotoDetail(photo: photo)
        }
    }
}

struct PhotoLibrary: View {
    let session: DemoSession
    @Binding var selection: DemoPhoto?
    @State private var filter = "All"

    var body: some View {
        let visible = filter == "Favorites" ? session.photos.filter(\.isFavorite) : session.photos
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LibraryHeading(count: session.photos.count, filter: $filter)
                    .padding(.horizontal, 20)
                PhotoGrid(photos: visible, selection: $selection)
                Text("\(visible.count) items · Synced just now")
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(.bottom, 28)
            }.padding(.top, 10)
        }
        .background(DemoSurface.canvas)
        .accessibilityIdentifier("photos.library")
    }
}

struct LibraryHeading: View {
    let count: Int
    @Binding var filter: String
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Little moments, kept forever.").font(.subheadline)
                Text("\(count) items").font(.footnote)
            }.foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Menu {
                Picker("Library filter", selection: $filter) {
                    Text("All").tag("All")
                    Text("Favorites").tag("Favorites")
                }
            } label: {
                Image(systemName: filter == "Favorites" ? "heart.fill" : "line.3.horizontal.decrease")
            }.buttonStyle(.glass).accessibilityLabel("Filter library")
        }
    }
}

struct PhotoGrid: View {
    let photos: [DemoPhoto]
    @Binding var selection: DemoPhoto?
    var columns = 3
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: columns), spacing: 2) {
            ForEach(photos) { photo in
                Button { selection = photo } label: {
                    PhotoTile(photo: photo)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(photo.name), photo \(photo.id + 1)")
                .accessibilityIdentifier("photo.\(photo.id)")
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
            VStack(alignment: .leading, spacing: 24) {
                Text("Your albums").font(.title2.bold())
                HStack {
                    Button { session.sheet = .trash } label: {
                        Label("Recently Deleted (\(session.recentlyDeleted.count))", systemImage: "trash")
                    }
                    Spacer()
                    Button { session.sheet = .history } label: {
                        Image(systemName: "clock.arrow.circlepath")
                    }.accessibilityLabel("Activity Log")
                }.buttonStyle(.glass)
                if !session.organizedPhotos.isEmpty {
                    NavigationLink {
                        ScrollView { PhotoGrid(photos: session.organizedPhotos, selection: $selection) }
                            .navigationTitle("Skydive Picks")
                    } label: {
                        AlbumCard(title: "Skydive Picks", asset: session.organizedPhotos.first?.asset ?? "Travel1",
                                  count: session.organizedPhotos.count)
                    }.buttonStyle(.plain)
                }
                ForEach([ScopeAlbum.vacation, .weekends]) { album in
                    NavigationLink {
                        ScrollView { PhotoGrid(photos: session.photos.filter { $0.album == album }, selection: $selection) }
                            .navigationTitle(album.rawValue)
                    } label: {
                        AlbumCard(title: album.rawValue, asset: album == .vacation ? "Travel5" : "Travel3",
                                  count: session.photos.filter { $0.album == album }.count)
                    }.buttonStyle(.plain)
                }
            }.padding(20)
        }
    }
}

struct AlbumCard: View {
    let title: String
    let asset: String
    let count: Int
    var body: some View {
        Color.clear.frame(height: 190)
            .overlay { Image(asset).resizable().scaledToFill() }
            .clipped()
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.title2.bold())
                    Text("\(count) items").font(.subheadline)
                }
                .foregroundStyle(.white).padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.35))
            }
            .clipShape(.rect(cornerRadius: 22))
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

struct AgentAccessory: View {
    let session: DemoSession
    var body: some View {
        Button { session.sheet = session.isAuthorized ? .activity : .grant } label: {
            HStack(spacing: 10) {
                AgentMark(size: 29)
                Text(session.isAuthorized ? "Skydive · Agent Access" : "Let Skydive help with Photos")
                    .font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
                Image(systemName: session.isAuthorized ? "checkmark.shield.fill" : "arrow.up.right")
                    .foregroundStyle(session.isAuthorized ? .green : .primary)
            }
            .padding(.horizontal, 17).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("photos.agentAccess")
    }
}
