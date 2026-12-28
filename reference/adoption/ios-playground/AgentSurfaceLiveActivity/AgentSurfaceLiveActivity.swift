import ActivityKit
import SwiftUI
import WidgetKit

@main
struct AgentSurfaceWidgets: WidgetBundle {
    var body: some Widget { SkydiveLiveActivity() }
}

struct SkydiveLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AgentActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "asterisk").font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.agentName).font(.headline)
                        if context.isStale || context.state.status != .paused {
                            Text(context.isStale ? "Open Photos to continue" : context.state.title)
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    ActivityStatusIcon(state: context.state, isStale: context.isStale)
                }
                ActivityProgress(state: context.state)
                ActivityControls(context: context)
            }
            .padding(18)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
            .widgetURL(context.attributes.activityURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.agentName, systemImage: "asterisk")
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ActivityStatusIcon(state: context.state, isStale: context.isStale)
                        .font(.headline)
                        .fixedSize()
                        // Keep the glyph inside the curved region's clipping boundary.
                        .frame(width: 32, height: 28)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Group {
                                if context.isStale {
                                    Text("Open Photos to continue")
                                } else if context.state.status == .paused {
                                    Text(context.state.scope)
                                } else {
                                    Text(context.state.title)
                                }
                            }.lineLimit(1)
                            Spacer(minLength: 8)
                            Text("\(context.state.progress) of \(context.state.total)").monospacedDigit()
                        }.font(.caption).foregroundStyle(.secondary)
                        ProgressView(value: Double(context.state.progress), total: Double(max(1, context.state.total)))
                            .tint(context.state.status == .paused ? .orange : .green)
                            .accessibilityLabel("Photos processed")
                        ActivityControls(context: context)
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 6)
                }
            } compactLeading: {
                Image(systemName: "asterisk")
                    .foregroundStyle(.white)
                    .accessibilityLabel("Skydive")
            } compactTrailing: {
                if context.state.status == .running && !context.isStale {
                    Text("\(context.state.progress)/\(context.state.total)")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.green)
                        .contentTransition(.numericText())
                        .accessibilityLabel("\(context.state.progress) of \(context.state.total) photos")
                } else {
                    ActivityStatusIcon(state: context.state, isStale: context.isStale)
                }
            } minimal: {
                ActivityStatusIcon(state: context.state, isStale: context.isStale)
            }
            .widgetURL(context.attributes.activityURL)
            .keylineTint(.green)
        }
    }
}

private struct ActivityProgress: View {
    let state: AgentActivityAttributes.ContentState
    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Text(state.scope).lineLimit(1)
                Spacer(minLength: 8)
                Text("\(state.progress) of \(state.total)").monospacedDigit()
                    .contentTransition(.numericText())
            }.font(.caption).foregroundStyle(.secondary)
            ProgressView(value: Double(state.progress), total: Double(max(1, state.total)))
                .tint(state.status == .paused ? .orange : .green)
                .accessibilityLabel("Photos processed")
                .accessibilityValue("\(state.progress) of \(state.total)")
        }
    }
}

private struct ActivityStatusIcon: View {
    let state: AgentActivityAttributes.ContentState
    let isStale: Bool
    var body: some View {
        Image(systemName: isStale ? "clock.badge.exclamationmark" : state.symbol)
            .foregroundStyle(state.status == .paused || state.status == .needsAccess || isStale ? .orange : .green)
            .accessibilityLabel(isStale ? "Open Photos for current status" : state.title)
    }
}

private struct ActivityControls: View {
    let context: ActivityViewContext<AgentActivityAttributes>
    var body: some View {
        HStack(spacing: 10) {
            if context.state.canPauseOrResume && !context.isStale {
                Button(intent: SetAgentPausedIntent(grantID: context.attributes.grantID,
                                                   paused: context.state.status == .running)) {
                    Label {
                        Text(context.state.status == .running ? "Pause" : "Resume")
                    } icon: {
                        Image(systemName: context.state.status == .running ? "pause.fill" : "play.fill")
                    }
                    .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("liveActivity.pauseResume")
            }
            Link(destination: context.attributes.activityURL) {
                Label {
                    Text(context.state.status == .needsAccess ? "Review Access" : "Access")
                } icon: {
                    Image(systemName: "checkmark.shield")
                }
                .frame(maxWidth: .infinity)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .font(.subheadline.weight(.medium))
        .buttonStyle(.bordered)
        .controlSize(.small)
        .buttonBorderShape(.capsule)
        .tint(.white)
    }
}
