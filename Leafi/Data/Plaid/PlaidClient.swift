import Foundation

/// Sends HTTP requests (E-9: tests use a fake).
protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension URLSession: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}

struct PlaidCredentials: Sendable, Equatable {
    var clientID: String
    var secret: String
}

/// An error returned by Plaid's API.
struct PlaidError: Error, Equatable, Decodable {
    let type: String
    let code: String
    let message: String

    enum CodingKeys: String, CodingKey {
        case type = "error_type", code = "error_code", message = "error_message"
    }

    /// The bank needs the user to log in again (PL-7).
    var needsLogin: Bool { code == "ITEM_LOGIN_REQUIRED" }
}

/// Talks to Plaid's REST API. All calls are async and never touch the main thread (E-14).
struct PlaidClient: Sendable {
    let environment: PlaidEnvironment
    let credentials: PlaidCredentials
    let transport: HTTPTransport

    init(environment: PlaidEnvironment, credentials: PlaidCredentials, transport: HTTPTransport = URLSession.shared) {
        self.environment = environment
        self.credentials = credentials
        self.transport = transport
    }

    /// Decodes snake_case keys. Swift's decoder reads `Decimal` from the JSON number's digits,
    /// so amounts stay exact.
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    /// POSTs `body` (plus credentials) to `path` and decodes the reply.
    func post<Response: Decodable>(_ path: String, _ body: [String: Any]) async throws -> Response {
        var payload = body
        payload["client_id"] = credentials.clientID
        payload["secret"] = credentials.secret
        var request = URLRequest(url: environment.baseURL.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw (try? JSONDecoder().decode(PlaidError.self, from: data))
                ?? PlaidError(type: "HTTP", code: "\(response.statusCode)", message: "Unexpected response")
        }
        return try Self.decoder.decode(Response.self, from: data)
    }
}
