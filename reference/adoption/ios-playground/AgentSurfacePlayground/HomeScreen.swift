import SwiftUI

struct HomeScreen: View {
    let session: DemoSession
    let isActive: Bool
    let openPhotos: () -> Void
    let openChat: () -> Void
    let openAccess: () -> Void
    let openSettings: () -> Void
    @State private var searching = false

    var body: some View {
        GeometryReader { proxy in
            // Match the four SpringBoard columns while leaving room on narrower phones.
            let iconSize = min(68, max(44, (proxy.size.width - 76) / 5))
            VStack(spacing: 0) {
                HomeWidgets()
                    .padding(.horizontal, iconSize * 0.42)
                    .padding(.top, 28)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 4)) {
                    Button(action: openPhotos) {
                        HomeAppLabel(title: "Photos") { PhotosIcon(size: iconSize) }
                    }
                    .accessibilityIdentifier("home.photos")
                    Button(action: openSettings) {
                        HomeAppLabel(title: "Settings") {
                            settingsIcon(size: iconSize)
                        }
                    }
                    .accessibilityIdentifier("home.settings")
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)

                Spacer(minLength: 12)

                GlassEffectContainer(spacing: 8) {
                    VStack(spacing: 13) {
                        Button { searching = true } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "magnifyingglass").font(.system(size: 11, weight: .bold))
                                Text("Search").font(.system(size: 13, weight: .medium))
                            }
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .glassEffect(.clear.interactive(), in: .capsule)
                            .frame(minHeight: 44)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home.search")
                        HomeDock(size: iconSize, session: session, openChat: openChat, openAccess: openAccess)
                    }
                }
                .padding(.horizontal, 17)
                .padding(.bottom, 17)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .ignoresSafeArea(.container, edges: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityHidden(searching)
        .overlay {
            if searching {
                HomeSearch(close: { searching = false },
                           openPhotos: openPhotos, openSettings: openSettings, openChat: openChat)
            } else if isActive && session.isAuthorized && (session.state == .running || session.state == .paused) {
                HomeActivityIsland(session: session, openAccess: openAccess)
                    .id(session.grantID)
            }
        }
    }
}

struct HomeWallpaper: View {
    var body: some View {
        GeometryReader { geometry in
            Image("Travel2")
                .resizable().scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height)
                .overlay(.black.opacity(0.28))
                .clipped()
        }
        .ignoresSafeArea()
    }
}

private struct HomeAppLabel<Icon: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let icon: () -> Icon
    var body: some View {
        VStack(spacing: 8) {
            icon().shadow(color: .black.opacity(0.16), radius: 6, y: 3)
            HomeCaption(title: title)
        }
    }
}

private struct HomeCaption: View {
    let title: LocalizedStringResource

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 3)
    }
}

private struct HomeWidgets: View {
    var body: some View {
        HStack(spacing: 21) {
            VStack(alignment: .leading, spacing: 8) {
                Text(Date.now, format: .dateTime.weekday(.wide)).font(.caption.weight(.semibold)).foregroundStyle(.red)
                Text(Date.now, format: .dateTime.day()).font(.system(size: 50, weight: .light, design: .rounded))
                Spacer(minLength: 0)
                Text("A day to explore").font(.caption)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .aspectRatio(1, contentMode: .fit)
            .background(.regularMaterial, in: .rect(cornerRadius: 29))
            .widgetCaption("Calendar", id: "home.widget.calendar")
            ZStack(alignment: .bottomLeading) {
                Color.clear.overlay { Image("Travel1").resizable().scaledToFill() }
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 3) {
                    Text("VACATION").font(.caption2.weight(.bold))
                    Text("A little escape").font(.headline)
                }.foregroundStyle(.white).padding(14)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 29))
            .widgetCaption("Photos", id: "home.widget.photos")
        }
    }
}

private extension View {
    func widgetCaption(_ title: LocalizedStringResource, id: String) -> some View {
        VStack(spacing: 0) {
            self
            HomeCaption(title: title)
                .accessibilityIdentifier(id)
                .padding(.top, 6)
                .frame(minHeight: 38, alignment: .top)
        }
    }
}

private struct HomeDock: View {
    let size: CGFloat
    let session: DemoSession
    let openChat: () -> Void
    let openAccess: () -> Void

    var body: some View {
        let inset = size * 0.295
        let radius = size * 0.24 + inset
        HStack(spacing: 0) {
            DockGlyph(size: size, symbol: "phone.fill")
            Spacer(minLength: 0)
            CompassIcon(size: size)
            Spacer(minLength: 0)
            DockGlyph(size: size, symbol: "message.fill")
            Spacer(minLength: 0)
            Button(action: openChat) {
                Label {
                    Text("Skydive")
                } icon: {
                    AgentMark(size: size)
                }
                .labelStyle(.iconOnly)
            }
            .frame(width: size, height: size)
            .contentShape(.contextMenuPreview, .rect(cornerRadius: size * 0.25))
            .buttonStyle(.plain)
            .accessibilityLabel("Skydive")
            .accessibilityIdentifier("home.skydive")
            .accessibilityValue(session.isAuthorized ? Text(session.statusTitle) : Text(""))
            .contextMenu {
                Button("Agent Access", systemImage: "checkmark.shield", action: openAccess)
                if session.isAuthorized && session.liveActivityState.canPauseOrResume {
                    let paused = session.state == .paused
                    Button(paused ? "Resume Skydive" : "Pause Skydive",
                           systemImage: paused ? "play.fill" : "pause.fill",
                           action: session.togglePause)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .padding(inset)
        .glassEffect(.regular, in: .rect(cornerRadius: radius, style: .continuous))
    }
}

private struct DockGlyph: View {
    let size: CGFloat
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .foregroundStyle(.white.gradient)
            .frame(width: size * 0.72, height: size * 0.72)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: [Color(red: 0.39, green: 0.94, blue: 0.46),
                                        Color(red: 0.03, green: 0.78, blue: 0.19)],
                               startPoint: .top, endPoint: .bottom),
                in: .rect(cornerRadius: size * 0.24)
            )
            .accessibilityHidden(true)
    }
}

private struct CompassIcon: View {
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            context.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            context.scaleBy(x: canvas.width, y: canvas.width)
            let face = Path(ellipseIn: CGRect(x: -0.465, y: -0.465, width: 0.93, height: 0.93))
            context.fill(face, with: .linearGradient(
                Gradient(colors: [.cyan, .blue]), startPoint: CGPoint(x: 0, y: -0.46),
                endPoint: CGPoint(x: 0, y: 0.46)))
            for tick in 0..<60 {
                var mark = Path()
                mark.move(to: CGPoint(x: 0, y: -0.439))
                mark.addLine(to: CGPoint(x: 0, y: tick.isMultiple(of: 2) ? -0.39 : -0.418))
                context.stroke(mark, with: .color(.white.opacity(0.86)), lineWidth: 0.008)
                context.rotate(by: .degrees(6))
            }
            context.rotate(by: .degrees(45))
            for color in [Color.red, .white] {
                var needle = Path()
                needle.move(to: CGPoint(x: 0, y: -0.418))
                needle.addLine(to: CGPoint(x: 0.058, y: 0))
                needle.addLine(to: CGPoint(x: -0.058, y: 0))
                needle.closeSubpath()
                context.fill(needle, with: .color(color))
                context.rotate(by: .degrees(180))
            }
            context.fill(Path(ellipseIn: CGRect(x: -0.026, y: -0.026, width: 0.052, height: 0.052)),
                         with: .color(.white))
        }
        .frame(width: size, height: size)
        .background(.white, in: .rect(cornerRadius: size * 0.24))
        .accessibilityHidden(true)
    }
}

private struct HomeSearch: View {
    let close: () -> Void
    let openPhotos: () -> Void
    let openSettings: () -> Void
    let openChat: () -> Void
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Search", text: $query)
                        .focused($focused)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("home.searchField")
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
                .glassEffect()
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                    .buttonStyle(.glass)
                    .controlSize(.large)
            }
            VStack(spacing: 0) {
                result("Photos", action: openPhotos) { PhotosIcon(size: 38) }
                result("Settings", action: openSettings) { settingsIcon(size: 38) }
                result("Skydive", action: openChat) { AgentMark(size: 38) }
            }
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .background { Rectangle().fill(.ultraThinMaterial).ignoresSafeArea().onTapGesture(perform: close) }
        .onAppear { focused = true }
        .accessibilityAction(.escape, close)
    }

    @ViewBuilder private func result<Icon: View>(_ title: LocalizedStringResource, action: @escaping () -> Void,
                                                 @ViewBuilder icon: () -> Icon) -> some View {
        if query.isEmpty || String(localized: title).localizedCaseInsensitiveContains(query) {
            Button {
                close()
                action()
            } label: {
                HStack(spacing: 12) {
                    icon()
                    Text(title)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.result.\(title.key)")
        }
    }
}

private func settingsIcon(size: CGFloat) -> some View {
    Image(systemName: "gearshape.fill")
        .font(.system(size: size * 0.63))
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .background(.gray.gradient, in: .rect(cornerRadius: size * 0.24))
        .accessibilityHidden(true)
}
