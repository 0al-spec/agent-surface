import SwiftUI

struct HomeScreen: View {
    let session: DemoSession
    let openPhotos: () -> Void
    let openChat: () -> Void
    let openAccess: () -> Void
    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            HomeGreeting()
                .padding(.top, 26)
            HomeWidgets()
            HStack(alignment: .top, spacing: 34) {
                Button(action: openPhotos) {
                    HomeAppLabel(title: "Photos") { PhotosIcon() }
                }
                .accessibilityIdentifier("home.photos")
                Button(action: openChat) {
                    HomeAppLabel(title: "Skydive") { AgentMark(size: 62) }
                }
                .accessibilityIdentifier("home.skydive")
                Button(action: openSettings) {
                    HomeAppLabel(title: "Settings") {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 39, weight: .regular))
                            .foregroundStyle(.white)
                            .frame(width: 62, height: 62)
                            .background(.gray.gradient, in: .rect(cornerRadius: 15))
                    }
                }
                .accessibilityIdentifier("home.settings")
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 18)
            Text("Agent Surface · Interactive concept")
                .font(.caption).foregroundStyle(.white.opacity(0.75))
            HomeDock(session: session, action: openAccess)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 18)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

struct HomeGreeting: View {
    var body: some View {
        VStack(spacing: 2) {
            Text("Your photos. Your agent.").font(.title2.weight(.medium))
            Text("A little more possibility.").font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.25), radius: 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HomeAppLabel<Icon: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let icon: () -> Icon
    var body: some View {
        VStack(spacing: 8) {
            icon().shadow(color: .black.opacity(0.16), radius: 6, y: 3)
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 3)
        }
    }
}

struct HomeWidgets: View {
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(Date.now, format: .dateTime.weekday(.wide)).font(.caption.weight(.semibold)).foregroundStyle(.red)
                Text(Date.now, format: .dateTime.day()).font(.system(size: 50, weight: .light, design: .rounded))
                Spacer(minLength: 0)
                Text("A day to explore").font(.caption)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .aspectRatio(1, contentMode: .fit)
            .background(.regularMaterial, in: .rect(cornerRadius: 25))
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
            .clipShape(.rect(cornerRadius: 25))
        }
    }
}

struct HomeDock: View {
    let session: DemoSession
    let action: () -> Void
    var body: some View {
        Group {
            if session.isAuthorized {
                AgentActivityBar(session: session, location: .home, openAccess: action)
                    .padding(.vertical, 14)
            } else {
                Button(action: action) {
                    HStack(spacing: 12) {
                        AgentMark(size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Try it with Skydive").font(.headline)
                            Text("Open Photos and choose access").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.headline)
                    }
                    .padding(17)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.trySkydive")
            }
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28))
    }
}
