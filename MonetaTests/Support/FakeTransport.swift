import Foundation
@testable import Moneta

/// Records requests and replies with canned JSON, keyed by URL path.
final class FakeTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: (Int, String)] = [:]
    private(set) var requests: [URLRequest] = []

    func reply(to path: String, status: Int = 200, json: String) {
        lock.withLock { responses[path] = (status, json) }
    }

    func body(of path: String) throws -> [String: Any] {
        let request = try lock.withLock { try requests.first { $0.url?.path() == path }.unwrap() }
        return try JSONSerialization.jsonObject(with: request.httpBody.unwrap()) as! [String: Any]
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path()
        let (status, json) = lock.withLock { requests.append(request); return responses[path] ?? (404, "{}") }
        return (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

struct Missing: Error {}
extension Optional {
    func unwrap() throws -> Wrapped { guard let self else { throw Missing() }; return self }
}
