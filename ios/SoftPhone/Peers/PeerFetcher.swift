import Foundation

enum PeerError: Error, Equatable {
    case badLogin
    case server(Int)
    case network

    var text: String {
        switch self {
        case .badLogin: return "The peer list login was refused"
        case .server(let code): return "The peer list is not available (\(code))"
        case .network: return "Cannot reach the peer list"
        }
    }
}

protocol PeerFetching {
    func fetch() async throws -> String
}

/// HTTPS GET with HTTP basic login. The login is sent at once, not after a challenge.
struct URLSessionPeerFetcher: PeerFetching {
    let url: URL
    let user: String
    let password: String
    var session: URLSession = .shared

    func fetch() async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 10)
        if !user.isEmpty {
            request.setValue("Basic " + Data("\(user):\(password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        }
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request) } catch { throw PeerError.network }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 || code == 403 { throw PeerError.badLogin }
        guard code == 200 else { throw PeerError.server(code) }
        return String(decoding: data, as: UTF8.self)
    }
}
