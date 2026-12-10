import Foundation

/// What the status icon shows (SPEC.md section 4).
enum Registration: Equatable {
    case off
    case registering
    case registered(server: String)
    case failed(FailReason, code: Int)
}

enum FailReason { case badCredentials, unreachable, noNetwork, serverBusy, engine, other }

extension Registration {
    var label: String {
        switch self {
        case .off: return "Not registered"
        case .registering: return "Registering..."
        case .registered(let server): return "Registered to \(server)"
        case .failed(let reason, let code):
            switch reason {
            case .badCredentials: return "Wrong user or password"
            case .unreachable: return "Server not reachable"
            case .noNetwork: return "No network"
            case .serverBusy: return "Server busy"
            case .engine: return "The phone engine stopped"
            case .other: return "Failed (code \(code))"
            }
        }
    }
}

/// The reason for a failed REGISTER: `code` is the SIP answer, 0 when there was none.
func failureReason(code: Int, networkUp: Bool) -> FailReason {
    if !networkUp { return .noNetwork }
    switch code {
    case 401, 403: return .badCredentials
    case 0, 408: return .unreachable
    case 500...599: return .serverBusy
    default: return .other
    }
}
