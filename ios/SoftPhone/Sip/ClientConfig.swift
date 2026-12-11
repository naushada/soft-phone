import Foundation

/// The Lua file the client library reads (stun repo, docs/configuration.md). Every value
/// comes from validated settings, so none can hold a quote or a backslash.
enum ClientConfig {
    static let localSipPort = 5090

    static func lua(_ s: AccountSettings, accountFile: String, resolvConf: String? = nil,
                    localAddress: String? = nil) -> String {
        let name = s.effectiveDisplayName
        var out = "return {\n"
        out += "  from = \"sip:\(s.server)\",\n"
        out += "  registrar = \"sip:\(s.server):\(s.port)\",\n"
        out += "  account_file = \"\(accountFile)\",\n"
        if let resolvConf { out += "  resolv_conf = \"\(resolvConf)\",\n" }
        if !name.isEmpty { out += "  display_name = \"\(name)\",\n" }
        // bound to one address when it is known (see LocalAddress), else to all of them
        let transport = s.transport == .tcp ? "tcp" : "udp"
        out += "  local_url = \"sip:\(localAddress ?? "0.0.0.0"):\(localSipPort);transport=\(transport)\",\n"
        out += "  register_refresh_ms = \((Int(s.expirySeconds) ?? 300) * 1000),\n"
        out += "  stun_enabled = true,\n"
        out += "  stun_server = \"stun.l.google.com:19302\",\n"
        out += "  rtp_port_min = 30000,\n"
        out += "  rtp_port_max = 40000,\n"
        out += "  audio_device = \"default\",\n"
        out += "  auto_answer = false,\n"
        out += "  ring_timeout_ms = 30000,\n"
        out += "  log_hex = false,\n"
        out += "  log_level = { sip = \"notice\", rtp = \"warning\", audio = \"warning\", client = \"notice\" },\n"
        out += "}\n"
        return out
    }
}
