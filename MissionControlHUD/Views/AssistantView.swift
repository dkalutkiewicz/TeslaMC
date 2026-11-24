import SwiftUI

/// Ask Bob / watsonx Orchestrate.
struct AssistantView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @ObservedObject var session: AssistantSession
    @Environment(\.dismiss) private var dismiss

    private let chips = [
        "Why is my tire pressure low?",
        "Create a work order for wipers",
        "Show my service history",
        "What needs service soon?"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Picker("Assistant", selection: $session.kind) {
                    ForEach(AssistantKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            let msgs = session.messages(for: session.kind)
                            if msgs.isEmpty {
                                Text("Ask \(session.kind.rawValue) about your Tesla, service alerts, or Maximo work orders.")
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 20)
                            }
                            ForEach(msgs) { m in
                                bubble(m).id(m.id)
                            }
                            if session.isSending { ProgressView().padding(.leading) }
                        }
                        .padding(.horizontal)
                    }
                    .onChange(of: session.messages.count) { _, _ in
                        if let last = session.messages(for: session.kind).last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(chips, id: \.self) { chip in
                            Button(chip) {
                                session.draft = chip
                                Task { await hud.ask() }
                            }
                            .font(.footnote)
                            .buttonStyle(.bordered)
                            .disabled(session.isSending)
                        }
                    }
                    .padding(.horizontal)
                }

                HStack {
                    TextField(hud.inputLocked ? "Typing locked while driving" : "Ask \(session.kind.rawValue)…",
                              text: $session.draft)
                        .textFieldStyle(.roundedBorder)
                        .disabled(hud.inputLocked)
                        .submitLabel(.send)
                        .onSubmit { Task { await hud.ask() } }
                    Button {
                        Task { await hud.ask() }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 30))
                    }
                    .disabled(session.isSending || session.draft.trimmed.isEmpty)
                }
                .padding([.horizontal, .bottom])
            }
            .navigationTitle("Ask \(session.kind.rawValue)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private func bubble(_ m: ChatMessage) -> some View {
        let isUser = m.role == "user"
        return HStack {
            if isUser { Spacer(minLength: 40) }
            Text(m.text)
                .padding(10)
                .background(isUser ? Theme.accent : Theme.panel, in: RoundedRectangle(cornerRadius: 14))
            if !isUser { Spacer(minLength: 40) }
        }
    }
}
