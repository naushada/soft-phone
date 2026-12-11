import Foundation

/// Runs the SIP client linked into the app (the stun repo's sip_phone library) and talks to it
/// over its two descriptors. One client per process: a new `register` stops the old one first.
final class LibraryEngine: SipEngine {
    var listener: ((EngineEvent) -> Void)?
    var callListener: ((CallEvent) -> Void)?

    private let directory: URL
    private let networkUp: () -> Bool
    private let queue = DispatchQueue(label: "softphone.engine")  // starts and stops, one at a time
    private var current: Run?

    /// `directory` holds the config and the login the client saves; it is private to the app.
    init(directory: URL, networkUp: @escaping () -> Bool = { true }) {
        self.directory = directory
        self.networkUp = networkUp
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var url = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    private var accountFile: URL { directory.appendingPathComponent("account.lua") }
    private var resolvFile: URL { directory.appendingPathComponent("resolv.conf") }
    private var configFile: URL { directory.appendingPathComponent("config.lua") }

    /// The client or the reader that owns it. Whoever stops the client holds `lock`, so a
    /// write never meets a freed descriptor.
    private final class Run {
        let settings: AccountSettings
        let phone: OpaquePointer
        let commandFd: Int32
        let eventFd: Int32
        let lock = NSLock()
        var stopping = false
        var alive = true
        var deadline: Date?
        /// A call command is outstanding: an ERROR line then belongs to the call.
        var callPending = false
        let done = DispatchSemaphore(value: 0)

        init(settings: AccountSettings, phone: OpaquePointer) {
            self.settings = settings
            self.phone = phone
            commandFd = sip_phone_command_fd(phone)
            eventFd = sip_phone_event_fd(phone)
        }

        func send(_ line: String) {
            lock.lock(); defer { lock.unlock() }
            guard alive else { return }
            var bytes = Array(line.utf8)[...]
            while !bytes.isEmpty {
                let n = bytes.withUnsafeBytes { write(commandFd, $0.baseAddress, $0.count) }
                if n <= 0 { return }
                bytes = bytes.dropFirst(n)
            }
        }

        func requestStop(wait: TimeInterval) {
            lock.lock()
            let first = !stopping
            stopping = true
            deadline = Date().addingTimeInterval(wait)
            lock.unlock()
            if first { send(ControlProtocol.quit) }
        }

        func setCallPending(_ on: Bool) { lock.lock(); callPending = on; lock.unlock() }
        func takeCallPending() -> Bool { lock.lock(); defer { lock.unlock() }; let was = callPending; callPending = false; return was }
        var hasCallPending: Bool { lock.lock(); defer { lock.unlock() }; return callPending }

        var isStopping: Bool { lock.lock(); defer { lock.unlock() }; return stopping }
        var deadlinePassed: Bool { lock.lock(); defer { lock.unlock() }; return deadline.map { Date() > $0 } ?? false }

        func release() {
            lock.lock()
            alive = false
            sip_phone_stop(phone)  // closes both descriptors
            lock.unlock()
        }
    }

    func register(_ settings: AccountSettings) {
        queue.async { [self] in
            stopCurrent()
            // the password lives only in the Keychain: forget what the client saved
            try? FileManager.default.removeItem(at: accountFile)
            do {
                try dnsServers().write(to: resolvFile, atomically: true, encoding: .utf8)
                try ClientConfig.lua(settings, accountFile: accountFile.path, resolvConf: resolvFile.path,
                                     localAddress: LocalAddress.toward(host: settings.server, port: settings.port))
                    .write(to: configFile, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configFile.path)
            } catch {
                return emit(EngineEvent(kind: .error, text: "cannot write the config"))
            }
            guard let phone = sip_phone_start(configFile.path) else {
                return emit(EngineEvent(kind: .error, text: "cannot start the client"))
            }
            let run = Run(settings: settings, phone: phone)
            current = run
            Thread { [self] in read(run) }.start()
        }
    }

    /// The SIP library reads its DNS servers from a resolv.conf file, and iOS has none: write
    /// one from the servers the phone is using, or well-known public ones if it reports none.
    private func dnsServers() -> String {
        var buffer = [CChar](repeating: 0, count: 512)
        let found = soft_phone_dns_servers(&buffer, UInt(buffer.count))
        let text = String(cString: buffer)
        return found > 0 ? text : "nameserver 1.1.1.1\nnameserver 8.8.8.8\n"
    }

    func call(_ address: String) {
        guard let line = ControlProtocol.call(address) else {
            return emitCall(.error("not a valid address"))
        }
        queue.async { [self] in
            guard let run = current else { return emitCall(.error("not registered")) }
            run.setCallPending(true)
            run.send(line)
        }
    }

    func hangup() {
        queue.async { [self] in current?.send(ControlProtocol.hangup) }
    }

    func answer() {
        queue.async { [self] in current?.send(ControlProtocol.answer) }
    }

    func decline() {
        queue.async { [self] in current?.send(ControlProtocol.decline) }
    }

    func unregister() {
        queue.async { [self] in stopCurrent() }
    }

    private func stopCurrent() {
        guard let run = current else { return }
        current = nil
        run.requestStop(wait: 3.5)
        run.done.wait()
    }

    private func read(_ run: Run) {
        var pending = Data()
        var sentAccount = false
        var chunk = [UInt8](repeating: 0, count: 512)
        reading: while true {
            var fd = pollfd(fd: run.eventFd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&fd, 1, 200)
            if run.deadlinePassed { break }  // it did not quit in time; sip_phone_stop forces it
            if ready < 0 { if errno == EINTR { continue }; break }
            if ready == 0 { continue }
            let n = Foundation.read(run.eventFd, &chunk, chunk.count)
            if n <= 0 { break }  // end of file: the client has stopped
            pending.append(contentsOf: chunk[0..<n])
            while let newline = pending.firstIndex(of: 10) {
                let line = String(decoding: pending[pending.startIndex..<newline], as: UTF8.self)
                pending.removeSubrange(pending.startIndex...newline)
                if handle(line, run, &sentAccount) == false { break reading }
            }
        }
        let stopped = run.isStopping
        run.release()
        emit(stopped ? EngineEvent(kind: .cleared) : EngineEvent(kind: .error, text: "the client exited"))
        run.done.signal()
    }

    /// False when the loop should end.
    private func handle(_ line: String, _ run: Run, _ sentAccount: inout Bool) -> Bool {
        let stopping = run.isStopping
        switch ControlProtocol.parse(line) {
        case .needAccount:
            if !sentAccount {
                sentAccount = true
                run.send(ControlProtocol.account(run.settings.username, run.settings.password))
            }
        case .registered:
            if !stopping { emit(EngineEvent(kind: .ok)) }
        case .registerFailed(let code):
            if !stopping { emit(EngineEvent(kind: .failed, code: code, networkUp: networkUp())) }
        case .error(let text):
            if stopping { break }
            if run.takeCallPending() { emitCall(.error(text)) } else { emit(EngineEvent(kind: .error, text: text)) }
        case .ringing:
            if !stopping { emitCall(.ringing) }
        case .incoming(let uri, let name):
            if !stopping { emitCall(.incoming(uri: uri, name: name)) }
        case .connected:
            if !stopping { emitCall(.connected) }
        case .ended(let reason):
            _ = run.takeCallPending()
            if !stopping { emitCall(.ended(reason)) }
        case .other:
            break
        }
        return true
    }

    private func emit(_ event: EngineEvent) { listener?(event) }
    private func emitCall(_ event: CallEvent) { callListener?(event) }
}
