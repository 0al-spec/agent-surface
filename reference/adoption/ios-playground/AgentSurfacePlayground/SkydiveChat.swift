import SwiftUI

/// A scripted conversation. Only Photos can issue or change an actual Grant.
struct SkydiveChat: View {
    let session: DemoSession
    let openPhotos: () -> Void

    private static let starter = String(localized: "Help me organize today’s photos into albums.")
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var composing: Bool
    @State private var draft = ""
    @State private var messages = [Message(text: starter)]
    @State private var thinking = true
    @State private var position = ScrollPosition(edge: .top)

    private struct Message: Identifiable {
        let id = UUID()
        let text: String
        var answer: LocalizedStringResource?

        enum Topic { case organize, trash, revoke, other }

        var topic: Topic {
            if ["отозва", "отзыв", "revoke"].contains(where: text.localizedCaseInsensitiveContains) { return .revoke }
            if ["удал", "корзин", "delete", "trash"].contains(where: text.localizedCaseInsensitiveContains) { return .trash }
            let keywords = ["фото", "альбом", "сним", "photo", "album", "picture"]
            return keywords.contains(where: text.localizedCaseInsensitiveContains) ? .organize : .other
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    ForEach(messages) { message in
                        userBubble(message.text)
                        if message.id == messages.last?.id && thinking {
                            HStack(spacing: 6) {
                                Text("Thinking")
                                Image(systemName: "ellipsis")
                                    .symbolEffect(.variableColor.iterative, isActive: !reduceMotion)
                            }
                            .foregroundStyle(.secondary)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("chat.thinking")
                        } else {
                            reply(to: message, latest: message.id == messages.last?.id)
                                .transition(.opacity)
                        }
                    }
                }
                .frame(maxWidth: 580)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
            }
            .scrollPosition($position)
            .scrollDismissesKeyboard(.interactively)
            .overlay {
                if messages.isEmpty { welcome }
            }
            .safeAreaBar(edge: .bottom) { composer }
            .navigationTitle("Skydive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("New Chat", systemImage: "square.and.pencil") {
                        composing = false
                        draft = ""
                        messages = []
                        thinking = false
                    }
                    .accessibilityIdentifier("chat.new")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close Skydive", systemImage: "xmark", role: .cancel) { dismiss() }
                        .accessibilityIdentifier("chat.close")
                }
            }
        }
        .task(id: messages.last?.id) {
            guard !messages.isEmpty, thinking else { return }
            do { try await Task.sleep(for: .milliseconds(950)) } catch { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                thinking = false
                position.scrollTo(edge: .bottom)
            }
        }
    }

    private func userBubble(_ text: String) -> some View {
        Text(text)
            .font(.body)
            .lineSpacing(3)
            .foregroundStyle(Color(uiColor: .systemTeal).mix(with: .primary, by: 0.5))
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(Color.cyan.opacity(0.13), in: .rect(cornerRadius: 23))
            .padding(.leading, 44)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityIdentifier("chat.question")
    }

    @ViewBuilder
    private func reply(to message: Message, latest: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            switch message.topic {
            case .revoke:
                Text("In Photos, tap Skydive above the tabs. Scroll to the bottom of **Agent Access** and tap **Revoke Access**.")
            case .trash:
                Text("I can move duplicates to Trash if you allow it. You can restore them from **Recently Deleted**.")
            case .organize:
                Text(message.answer ?? response)
                if message.answer == nil {
                    PhotosRequest(session: session) {
                        composing = false
                        openPhotos()
                    }
                }
            case .other:
                Text("In this demo I can organize your photos. Try asking about today’s photos.")
                if latest { suggestion }
            }
        }
        .lineSpacing(3)
    }

    private var response: LocalizedStringResource {
        guard session.isAuthorized else {
            return "I’ll put today’s photos in **Skydive Picks**. Choose which photos I can view and add to the album in Photos."
        }
        guard session.isOrganizing && !session.needsViewAccess else {
            return "I need permission to view photos and manage albums. Tap **Edit Access** in Photos to change these permissions."
        }
        switch session.state {
        case .completed:
            if session.organizedPhotos.isEmpty { return "Done. You can review the changes in the **Activity Log** in Photos." }
            return "Done! Open **Collections** in Photos to see **Skydive Picks**."
        case .paused: return "I’ve paused work on the album. You can resume in Photos."
        default: return "I’m adding your selected photos to **Skydive Picks**. You can follow my progress in Photos."
        }
    }

    private var welcome: some View {
        VStack(spacing: 12) {
            Text("How can I help?").font(.title2.weight(.medium))
            suggestion
        }
        .padding(.horizontal, 24)
    }

    private var suggestion: some View {
        Button("Organize today’s photos", systemImage: "photo.on.rectangle") {
            send(Self.starter)
        }
        .buttonStyle(.glass)
        .accessibilityIdentifier("chat.suggestion")
    }

    private var composer: some View {
        HStack(spacing: 6) {
            Menu {
                Button("Organize today’s photos", systemImage: "photo.on.rectangle") { send(Self.starter) }
                Button("Can you delete photos?", systemImage: "trash") { send(String(localized: "Can you delete photos?")) }
                Button("How do I revoke access?", systemImage: "lock") { send(String(localized: "How do I revoke access?")) }
            } label: {
                Image(systemName: "plus").font(.title3).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Suggested prompts")
            .accessibilityIdentifier("chat.prompts")
            .disabled(thinking)
            TextField("Message Skydive", text: $draft, axis: .vertical)
                .focused($composing)
                .lineLimit(1...4)
                .accessibilityIdentifier("chat.input")
            Button {
                send(draft)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 32))
                    .frame(width: 44, height: 44)
            }
            .disabled(thinking || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Send")
            .accessibilityIdentifier("chat.send")
        }
        .buttonStyle(.plain)
        .padding(4)
        .glassEffect(.regular, in: .rect(cornerRadius: 27))
        .padding(.horizontal, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: 620)
    }

    private func send(_ message: String) {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !thinking else { return }
        composing = false
        draft = ""
        let message = Message(text: text)
        // Only the latest organization request follows the live task.
        if message.topic == .organize, let previous = messages.lastIndex(where: { $0.topic == .organize }) {
            messages[previous].answer = response
        }
        messages.append(message)
        thinking = true
        position.scrollTo(edge: .bottom)
    }
}

private struct PhotosRequest: View {
    let session: DemoSession
    let openPhotos: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 12) {
                PhotosIcon(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Photos").font(.headline)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                if session.isAuthorized && session.isOrganizing && !session.needsViewAccess {
                    Image(systemName: session.liveActivityState.symbol)
                        .foregroundStyle(session.state == .paused ? .orange : .green)
                        .accessibilityHidden(true)
                }
            }
            if session.isAuthorized && session.isOrganizing && !session.needsViewAccess && session.state != .completed {
                ProgressView(value: Double(session.progress), total: Double(max(1, session.workTotal)))
                    .tint(session.state == .paused ? .orange : .green)
                    .accessibilityLabel("Photos processed")
            }
            Button(action: openPhotos) {
                HStack(spacing: 8) {
                    Text(session.isAuthorized ? "Open in Photos" : "Set Up Access in Photos")
                    Image(systemName: "arrow.up.right").font(.subheadline.weight(.semibold))
                }
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 10)
                .foregroundStyle(Color(uiColor: .systemBackground))
                .background(Color.primary, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chat.photos")
        }
        .padding(15)
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 26))
    }

    private var detail: LocalizedStringResource {
        guard session.isAuthorized else { return "Today · Photos and albums" }
        if session.needsViewAccess { return "View access required" }
        if !session.isOrganizing { return "No access to albums" }
        switch session.state {
        case .paused: return "Paused · \(session.progress) of \(session.workTotal)"
        case .completed: return "Processed · \(session.progress)"
        default: return "Added \(session.progress) of \(session.workTotal)"
        }
    }
}
