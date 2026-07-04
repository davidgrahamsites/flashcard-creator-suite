import Foundation

/// Fire-and-forget notifications to the local App Opener Hub Data Bus.
/// Never blocks the app and never surfaces an error — the bus may not be running.
enum DataBusClient {
    private static let endpoint = URL(string: "http://127.0.0.1:9800/apps/Flashcard%20Creator%20Suite/send")!

    static func send(_ content: String) {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 2

        let body: [String: Any] = [
            "content": content,
            "role": "assistant",
            "metadata": [:]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }
        request.httpBody = data

        URLSession.shared.dataTask(with: request) { _, _, _ in
            // Swallow all errors silently — the bus is best-effort.
        }.resume()
    }
}
