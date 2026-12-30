// What the client does when a server points it somewhere else, checked on its
// own: `client/tests/redirects.sh` compiles this with the app's own session
// delegate and runs it. The client has no test target, so this is a main that
// prints each promise and exits non-zero when one is broken.

import Foundation
import Network
import Synchronization

/// A tally of promises, so nothing in here needs a mutable global.
private struct Checks {
    private(set) var passed = 0
    private(set) var failures: [String] = []

    mutating func check(_ condition: Bool, _ what: String) {
        if condition {
            passed += 1
            print("ok   - \(what)")
        } else {
            print("FAIL - \(what)")
            failures.append(what)
        }
    }
}

/// A server on the loopback address that keeps every request it is sent and
/// answers each with the same head.
nonisolated private final class StandIn: Sendable {
    private let listener: NWListener
    private let requests = Mutex<[String]>([])
    var received: [String] { requests.withLock { $0 } }
    var address: String { "http://127.0.0.1:\(listener.port!.rawValue)" }

    init(answering head: String) async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        let (states, state) = AsyncStream<NWListener.State>.makeStream()
        listener.stateUpdateHandler = { state.yield($0) }
        listener.newConnectionHandler = { [weak self] connection in
            connection.start(queue: .global())
            self?.read(connection, "", head)
        }
        listener.start(queue: .global())
        for await now in states {
            if case .ready = now { break }
            if case .failed(let error) = now { throw error }
        }
    }

    private func read(_ connection: NWConnection, _ sofar: String, _ head: String) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, _ in
            let all = sofar + String(decoding: data ?? Data(), as: UTF8.self)
            let parts = all.components(separatedBy: "\r\n\r\n")
            let length = parts[0].lowercased().components(separatedBy: "content-length: ").dropFirst().first
                .flatMap { Int($0.prefix { $0.isNumber }) } ?? 0
            guard parts.count > 1, parts[1].utf8.count >= length else {
                if done { connection.cancel() } else { self?.read(connection, all, head) }
                return
            }
            self?.requests.withLock { $0.append(all) }
            connection.send(
                content: Data("HTTP/1.1 \(head)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8),
                completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}

private func chat(to address: String) -> URLRequest {
    var r = URLRequest(url: URL(string: address + "/v1/chat/completions")!)
    r.httpMethod = "POST"
    r.timeoutInterval = 10
    r.setValue("Bearer dummy-key", forHTTPHeaderField: "Authorization")
    r.httpBody = Data("a private conversation".utf8)
    return r
}

private func answer(_ status: Int, _ location: String?) -> HTTPURLResponse {
    HTTPURLResponse(
        url: URL(string: "http://192.0.2.10:8080/v1/models")!, statusCode: status, httpVersion: nil,
        headerFields: location.map { ["Location": $0] })!
}

@main struct RedirectTests {
    static func main() async throws {
        var t = Checks()
        let session = URLSession(configuration: .ephemeral, delegate: PinningDelegate(), delegateQueue: nil)

        // The stand-ins and the session work at all: without this, a second
        // server that got nothing would prove nothing.
        let plain = try await StandIn(answering: "200 OK")
        let (_, direct) = try await session.data(for: chat(to: plain.address))
        t.check((direct as? HTTPURLResponse)?.statusCode == 200, "an ordinary answer arrives")
        t.check(plain.received.first?.contains("a private conversation") == true, "and its server got the conversation")

        for status in ["301 Moved", "302 Found", "303 See Other", "307 Temporary", "308 Permanent"] {
            let other = try await StandIn(answering: "200 OK")
            let first = try await StandIn(answering: "\(status)\r\nLocation: \(other.address)/v1/chat/completions")
            // Both ways the app asks: a stream for a reply, a whole for the rest.
            let (_, streamed) = try await session.bytes(for: chat(to: first.address))
            let (_, whole) = try await session.data(for: chat(to: first.address))
            t.check(first.received.count == 2, "\(status): the chosen server was asked")
            t.check(other.received.isEmpty, "\(status): the other server was sent nothing")
            for response in [streamed, whole] {
                let told = (response as? HTTPURLResponse).flatMap(refusedRedirect)
                t.check(told?.contains(other.address) == true, "\(status): the other address is named")
            }
        }

        t.check(refusedRedirect(answer(200, "http://192.0.2.20/")) == nil, "an answer is not a redirect")
        t.check(refusedRedirect(answer(304, nil)) == nil, "nor is a response that names no address")
        let path = refusedRedirect(answer(301, "/v1/other"))
        t.check(path?.contains("different path") == true, "another path on the same server is told as that")
        let named = refusedRedirect(answer(307, "https://someone:secret@example.com:8443/a/b?c=d"))
        t.check(named?.contains("https://example.com:8443 ") == true, "only scheme, host and port are shown")
        t.check(named?.contains("secret") == false, "nothing else the server wrote is")
        let long = refusedRedirect(answer(307, "http://" + String(repeating: "a", count: 5000) + ".example/"))
        t.check(long.map { $0.count < 200 } == true, "a very long address is not shown")
        let odd = refusedRedirect(answer(307, "file:///etc/hosts"))
        t.check(odd.map { !$0.contains("etc") } == true, "an address that is no web address is not shown")

        print("\(t.passed) passed, \(t.failures.count) failed")
        if !t.failures.isEmpty { exit(1) }
    }
}
