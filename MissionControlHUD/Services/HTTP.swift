import Foundation

struct APIError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum HTTP {
    /// Sends a request and returns the raw response (does not throw on non-2xx).
    static func send(base: String,
                     path: String = "",
                     query: [URLQueryItem] = [],
                     method: String = "GET",
                     headers: [String: String] = [:],
                     body: Data? = nil,
                     timeout: TimeInterval = 15) async throws -> (Data, HTTPURLResponse) {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var comps = URLComponents(string: trimmed), comps.host != nil else {
            throw APIError("Invalid URL: \(base)")
        }
        var basePath = comps.path
        if basePath.hasSuffix("/") { basePath.removeLast() }
        comps.path = basePath + path
        if !query.isEmpty { comps.queryItems = (comps.queryItems ?? []) + query }
        guard let url = comps.url else { throw APIError("Invalid URL: \(base)\(path)") }

        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = method
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if body != nil, req.value(forHTTPHeaderField: "Content-Type") == nil {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        req.httpBody = body

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw APIError("No HTTP response") }
        return (data, http)
    }

    /// Same as `send` but throws a readable error on non-2xx.
    static func json(base: String,
                     path: String = "",
                     query: [URLQueryItem] = [],
                     method: String = "GET",
                     headers: [String: String] = [:],
                     body: Data? = nil,
                     timeout: TimeInterval = 15) async throws -> (Data, HTTPURLResponse) {
        let (data, http) = try await send(base: base, path: path, query: query, method: method,
                                          headers: headers, body: body, timeout: timeout)
        guard (200..<300).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8).map { String($0.prefix(200)) } ?? ""
            throw APIError("HTTP \(http.statusCode) \(snippet)")
        }
        return (data, http)
    }
}
