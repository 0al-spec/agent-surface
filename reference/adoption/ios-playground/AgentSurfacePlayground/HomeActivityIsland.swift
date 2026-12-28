import SwiftUI

/// Measure the two status areas from the camera outwards. A longer count
/// needs more room on the right and a little more breathing room on the left.
struct HomeIslandLayout: Equatable {
    static let cameraWidth: CGFloat = 125
    static let height: CGFloat = 37
    let screenWidth: CGFloat
    let leading: CGFloat
    let trailing: CGFloat

    init(width: CGFloat, state: AgentActivityAttributes.ContentState) {
        screenWidth = width
        let digits = String(state.progress).count + String(state.total).count
        leading = 28 + (state.status == .running && digits > 3 ? 3 : 0)
        trailing = state.status == .running ? 16.5 + 6.5 * CGFloat(digits) : 0
    }

    var capsuleWidth: CGFloat { leading + Self.cameraWidth + trailing }
    var offset: CGFloat { (trailing - leading) / 2 }
    var leftSpace: CGFloat { (screenWidth - Self.cameraWidth) / 2 - leading }
    var rightSpace: CGFloat { (screenWidth - Self.cameraWidth) / 2 - trailing }
    var showsCellular: Bool { rightSpace >= 106 }
    var clockScale: CGFloat { min(1, max(0.75, leftSpace / 119)) }
    // Keep the full-size symbol group until the counter leaves less than 110 pt.
    var indicatorScale: CGFloat { min(1, max(0.72, (rightSpace - 25) / 85)) }
}

/// SpringBoard inside the demo. ActivityKit owns the real Island outside it.
struct HomeActivityIsland: View {
    let session: DemoSession
    let openAccess: () -> Void
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let state = session.liveActivityState
        GeometryReader { geometry in
            // On Air the hardware cutout occupies the middle of the status row.
            // On phones with a notch and on iPad, stay below the system status bar.
            let top = geometry.safeAreaInsets.top
            let sharesStatusRow = top >= 59 && geometry.size.width < 600
            let inset = sharesStatusRow ? top - 48 : top + 4
            let width = min(390, geometry.size.width - 40)
            let layout = HomeIslandLayout(width: geometry.size.width, state: state)
            ZStack(alignment: .top) {
                if sharesStatusRow {
                    statusRow(layout)
                        .padding(.top, inset)
                        .allowsHitTesting(false)
                        .accessibilityHidden(expanded)
                        .opacity(expanded ? 0 : 1)
                }
                if expanded {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { expanded = false }
                        .accessibilityHidden(true)
                }
                ZStack(alignment: .top) {
                    if expanded {
                        panel(state, grantID: session.grantID)
                            .frame(width: width)
                            .transition(.opacity)
                    } else {
                        compact(state, layout: layout)
                            .transition(.opacity)
                    }
                }
                .foregroundStyle(.white)
                .background(.black)
                .clipShape(.rect(cornerRadius: expanded ? 46 : HomeIslandLayout.height / 2, style: .continuous))
                .shadow(color: .black.opacity(expanded ? 0.28 : 0), radius: 18, y: 10)
                .offset(x: expanded ? 0 : layout.offset)
                .padding(.top, inset)
                .accessibilityAction(.escape) { expanded = false }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: [.top, .bottom])
            .statusBarHidden(sharesStatusRow)
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: layout)
            .animation(reduceMotion ? nil : .spring(duration: 0.36, bounce: 0.12), value: expanded)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onChange(of: scenePhase) { if scenePhase != .active { expanded = false } }
        .onDisappear { expanded = false }
    }

    // The system keeps its indicators in their idle positions for an in-app overlay.
    // Only the clock is live. The other symbols are decorative.
    private func statusRow(_ layout: HomeIslandLayout) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 3) {
                TimelineView(.everyMinute) { context in
                    Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.system(size: 18, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .accessibilityIdentifier("home.island.clock")
                }
                if layout.leftSpace >= 100 {
                    Image(systemName: "bell.slash.fill")
                        .font(.system(size: 14))
                        .accessibilityHidden(true)
                }
            }
            .scaleEffect(layout.clockScale)
            .padding(.leading, 8)
            .frame(width: layout.leftSpace)
            Color.clear.frame(width: layout.capsuleWidth)
            HStack(spacing: 2) {
                if layout.showsCellular {
                    Image(systemName: "cellularbars").symbolRenderingMode(.hierarchical)
                        .font(.system(size: 15, weight: .semibold))
                        .transition(.scale.combined(with: .opacity))
                }
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent").font(.system(size: 20.5))
            }
            .font(.system(size: 16, weight: .semibold))
            .fixedSize()
            .scaleEffect(layout.indicatorScale)
            .padding(.trailing, 15)
            .frame(width: layout.rightSpace)
            .accessibilityHidden(true)
        }
        .foregroundStyle(.white)
        .frame(height: HomeIslandLayout.height)
    }

    private func compact(_ state: AgentActivityAttributes.ContentState, layout: HomeIslandLayout) -> some View {
        let running = state.status == .running
        return Button { expanded = true } label: {
            HStack(spacing: 0) {
                Image(systemName: running ? "asterisk" : state.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(running ? .white : .orange)
                    .padding(.leading, 4)
                    .frame(width: layout.leading)
                Color.clear.frame(width: HomeIslandLayout.cameraWidth)
                if running {
                    Text("\(state.progress)/\(state.total)")
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                        .foregroundStyle(.green)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .snappy, value: state.progress)
                        .padding(.trailing, 6)
                        .frame(width: layout.trailing)
                }
            }
            .frame(height: HomeIslandLayout.height)
            .contentShape(Capsule())
        }
        .accessibilityLabel(Text(state.title))
        .accessibilityValue("\(state.progress) of \(state.total)")
        .accessibilityIdentifier("home.island")
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in expanded = true })
    }

    private func panel(_ state: AgentActivityAttributes.ContentState, grantID: UUID) -> some View {
        let paused = state.status == .paused
        let tint: Color = state.status == .running ? .green : .orange
        return VStack(spacing: 0) {
            Button { expanded = false } label: {
                HStack(spacing: 9) {
                    Label("Skydive", systemImage: "asterisk")
                    Spacer()
                    Image(systemName: state.symbol).foregroundStyle(tint)
                        .frame(width: 24)
                }
                .font(.headline)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .accessibilityValue(Text(state.title))
            .accessibilityIdentifier("home.island.collapse")
            HStack {
                if paused { Text(state.scope) } else { Text(state.title) }
                Spacer(minLength: 6)
                Text("\(state.progress) of \(state.total)").monospacedDigit().fixedSize()
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("home.island.count")
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.62))
            .padding(.top, 6)
            ProgressView(value: Double(state.progress), total: Double(max(1, state.total)))
                .tint(tint)
                .environment(\.colorScheme, .dark)
                .accessibilityLabel("Photos processed")
                .padding(.top, 7)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: state.progress)
            HStack(spacing: 10) {
                if state.canPauseOrResume {
                    Button {
                        session.setPaused(!paused, for: grantID)
                    } label: {
                        Label {
                            Text(paused ? "Resume" : "Pause")
                        } icon: {
                            Image(systemName: paused ? "play.fill" : "pause.fill")
                        }
                    }
                    .accessibilityIdentifier("home.island.pauseResume")
                }
                Button {
                    expanded = false
                    openAccess()
                } label: {
                    Label {
                        Text(state.status == .needsAccess ? "Review Access" : "Access")
                    } icon: {
                        Image(systemName: "checkmark.shield")
                    }
                }
                .accessibilityIdentifier("home.island.access")
            }
            .buttonStyle(IslandControlStyle())
            .padding(.top, 1)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 18)
        .padding(.top, 7)
        .padding(.bottom, 15)
        .gesture(DragGesture(minimumDistance: 12).onEnded { drag in
            if drag.translation.height < -18 { expanded = false }
        })
    }
}

private struct IslandControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(.white.opacity(configuration.isPressed ? 0.48 : 0.32), in: .capsule)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}
