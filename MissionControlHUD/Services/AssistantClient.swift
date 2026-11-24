import Foundation
import AVFoundation

// MARK: - Assistants (Ask Bob / watsonx Orchestrate)

enum AssistantKind: String, CaseIterable, Identifiable {
    case bob = "Bob"
    case orchestrate = "Orchestrate"
    var id: String { rawValue }
}

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let agent: AssistantKind
    let role: String            // "user" | "assistant"
    let text: String
}

/// Generic chat client. Contract:
///   POST {endpoint}  { "messages": [{role, content}...], "stream": false }
///   -> OpenAI-style { choices[0].message.content }  OR  { response | message | output | text | answer | reply }
/// Point the endpoint at Bob / Orchestrate directly, or at a Mission Control proxy route.
struct AssistantClient {
    let endpoint: String
    let apiKey: String

    func send(history: [ChatMessage], system: String) async throws -> String {
        var msgs: [[String: String]] = [["role": "system", "content": system]]
        msgs += history.map { ["role": $0.role, "content": $0.text] }
        let payload: [String: Any] = ["messages": msgs, "stream": false]
        let body = try JSONSerialization.data(withJSONObject: payload)

        var headers = ["Accept": "application/json"]
        if !apiKey.isEmpty { headers["Authorization"] = "Bearer \(apiKey)" }

        let (data, _) = try await HTTP.json(base: endpoint, method: "POST",
                                            headers: headers, body: body, timeout: 60)
        return Self.extractText(data)
    }

    static func extractText(_ data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let choices = obj["choices"] as? [[String: Any]],
               let message = choices.first?["message"] as? [String: Any],
               let content = message["content"] as? String {
                return content
            }
            for key in ["response", "message", "output", "text", "answer", "reply"] {
                if let s = obj[key] as? String { return s }
            }
        }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

@MainActor
final class AssistantSession: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var draft = ""
    @Published var kind: AssistantKind = .bob
    @Published var isSending = false

    func messages(for kind: AssistantKind) -> [ChatMessage] {
        messages.filter { $0.agent == kind }
    }

    func send(context: String) async {
        let text = draft.trimmed
        guard !text.isEmpty, !isSending else { return }
        draft = ""
        let agent = kind
        messages.append(ChatMessage(agent: agent, role: "user", text: text))
        isSending = true

        let s = AppSettings.shared
        let endpoint = agent == .bob ? s.bobURL : s.orchestrateURL
        let key = KeychainStore.get(agent == .bob ? .bobAPIKey : .orchestrateAPIKey) ?? ""
        let reply: String

        if endpoint.trimmed.isEmpty {
            reply = s.demoMode
                ? Self.demoReply(for: text, agent: agent)
                : "\(agent.rawValue) isn't configured yet. Open Settings and add its endpoint."
        } else {
            do {
                reply = try await AssistantClient(endpoint: endpoint, apiKey: key)
                    .send(history: messages(for: agent), system: context)
            } catch {
                reply = "Couldn't reach \(agent.rawValue): \(error.localizedDescription)"
            }
        }

        messages.append(ChatMessage(agent: agent, role: "assistant", text: reply))
        isSending = false
        if s.speakReplies { SpeechService.shared.speak(reply) }
    }

    private static func demoReply(for text: String, agent: AssistantKind) -> String {
        let t = text.lowercased()
        if t.contains("tire") {
            return "Your rear right tire is at 34 PSI, below the 36 PSI alert level. Cooler weather or a slow leak are the usual causes. I can open a Maximo work order for an inspection."
        }
        if t.contains("wiper") {
            return "Your wiper blades have about 1,200 miles left and Austin has had recent rain. I'd schedule a replacement soon."
        }
        if t.contains("filter") {
            return "Your cabin air filter has about 500 miles of life left. It's a quick, low-priority replacement."
        }
        return "(\(agent.rawValue) demo) I can explain vehicle alerts, check Maximo work orders, or help schedule service."
    }
}

// MARK: - Speech

final class SpeechService {
    static let shared = SpeechService()
    private let synth = AVSpeechSynthesizer()

    func speak(_ text: String) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
        try? session.setActive(true)
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synth.speak(utterance)
    }
}
