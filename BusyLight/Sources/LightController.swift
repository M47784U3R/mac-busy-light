import Foundation

enum LightEndpoint: String, CaseIterable {
    case red
    case green
    case away
    case activate
    case deactivate
}

struct EndpointConfig: Codable, Equatable {
    var url: String = ""
    var method: String = "POST"
    var body: String = ""

    /// Empty is valid (means "not configured, skip this endpoint") — only a
    /// *non-empty* string that fails to parse as an http(s) URL is an error.
    /// Guards against e.g. a field ending up with the URL pasted twice in a
    /// row after a stray extra Cmd+V.
    var isValidOrEmpty: Bool {
        url.isEmpty || Self.isValidHTTPURL(url)
    }

    static func isValidHTTPURL(_ string: String) -> Bool {
        guard let components = URLComponents(string: string),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty
        else {
            return false
        }
        // A second "scheme://" anywhere in the string (most often in what
        // URLComponents otherwise accepts as a syntactically valid path) is
        // the signature of two URLs pasted back-to-back with no separator.
        guard string.components(separatedBy: "://").count <= 2 else { return false }
        return true
    }
}

/// Matches the JSON shape returned by the busy-light's own status endpoint,
/// same as consumed by the companion Stream Deck plugin (busy-light-control).
struct LightStatusResponse: Codable, Equatable {
    let status: String // "on" | "off"
    let red: Int?
    let green: Int?
    let blue: Int?
}

enum LightIconState: Equatable {
    case red
    case green
    case blue // used for "away"
    case gray
    case unknown

    static func from(_ status: LightStatusResponse?) -> LightIconState {
        guard let status else { return .unknown }
        guard status.status == "on" else { return .gray }
        if (status.red ?? 0) >= 200 { return .red }
        if (status.green ?? 0) >= 200 { return .green }
        if (status.blue ?? 0) >= 200 { return .blue }
        return .unknown
    }
}

@MainActor
final class LightController {
    private let session: URLSession
    private let maxRetries: Int
    private let timeout: TimeInterval
    private var lastError: String?

    var onError: ((String) -> Void)?

    init(timeout: TimeInterval = 5, maxRetries: Int = 2, session: URLSession? = nil) {
        self.timeout = timeout
        self.maxRetries = maxRetries
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = timeout
            self.session = URLSession(configuration: config)
        }
    }

    /// Awaits completion instead of firing-and-forgetting — used by tests that
    /// need to assert on the outcome of a trigger.
    @discardableResult
    func triggerAndWait(_ endpoint: LightEndpoint, config: EndpointConfig) async -> Bool {
        guard !config.url.isEmpty, let url = URL(string: config.url) else {
            log("\(endpoint.rawValue): no URL configured, skipping")
            return false
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = config.method
        if !config.body.isEmpty {
            request.httpBody = config.body.data(using: .utf8)
        }
        return await sendAndReport(request, endpoint: endpoint, attempt: 0)
    }

    private func sendAndReport(_ request: URLRequest, endpoint: LightEndpoint, attempt: Int) async -> Bool {
        do {
            let (_, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            return true
        } catch {
            if attempt < maxRetries {
                return await sendAndReport(request, endpoint: endpoint, attempt: attempt + 1)
            } else {
                log("\(endpoint.rawValue) failed after \(attempt + 1) attempts: \(error.localizedDescription)")
                return false
            }
        }
    }

    func trigger(_ endpoint: LightEndpoint, config: EndpointConfig) {
        Task {
            await triggerAndWait(endpoint, config: config)
        }
    }

    func fetchStatus(config: EndpointConfig) async -> LightStatusResponse? {
        guard !config.url.isEmpty, let url = URL(string: config.url) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = config.method.isEmpty ? "GET" : config.method
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            return try JSONDecoder().decode(LightStatusResponse.self, from: data)
        } catch {
            log("status fetch failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func log(_ message: String) {
        lastError = message
        AppLogger.shared.log("[LightController] \(message)")
        onError?(message)
    }
}
