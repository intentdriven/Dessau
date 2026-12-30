// What the checks in this folder share when they need a server to talk to: a
// tally of promises, and stand-in servers on this Mac's loopback address.

import Foundation
import Network
import Security
import Synchronization

/// A tally of promises, so nothing in here needs a mutable global.
struct Checks {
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
        // Into a pipe the lines are held back, and an error thrown later would
        // take them with it.
        fflush(nil)
    }
}

/// The certificate and key in a file, read into memory and never into a keychain.
nonisolated func identity(at path: String) throws -> SecIdentity {
    var items: CFArray?
    let status = SecPKCS12Import(try Data(contentsOf: URL(fileURLWithPath: path)) as CFData, [
        kSecImportExportPassphrase as String: "test", kSecImportToMemoryOnly as String: true,
    ] as CFDictionary, &items)
    guard status == errSecSuccess, let first = (items as? [[String: Any]])?.first,
          let found = first[kSecImportItemIdentity as String]
    else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    return found as! SecIdentity
}

/// A server on the loopback address that keeps every request it is sent and
/// answers each with the head it is given, which can be changed. Given
/// a file with a certificate and key, it speaks TLS with them. It closes each
/// connection after one answer unless it is told to keep them, or to trickle an
/// answer that never ends.
nonisolated final class StandIn: Sendable {
    private let listener: NWListener
    private let requests = Mutex<[String]>([])
    private let head: Mutex<String>
    private let opened = Mutex(0)
    private let keeps: Bool
    private let trickles: Bool
    /// How many connections were made to it.
    var connections: Int { opened.withLock { $0 } }
    var received: [String] { requests.withLock { $0 } }
    private let scheme: String
    var address: String { "\(scheme)://127.0.0.1:\(listener.port!.rawValue)" }

    func answer(_ next: String) { head.withLock { $0 = next } }

    init(answering first: String, as file: String? = nil, keepingConnections: Bool = false, trickling: Bool = false) async throws {
        head = Mutex(first)
        keeps = keepingConnections
        trickles = trickling
        scheme = file == nil ? "http" : "https"
        let parameters: NWParameters
        if let file {
            let tls = NWProtocolTLS.Options()
            sec_protocol_options_set_local_identity(tls.securityProtocolOptions, sec_identity_create(try identity(at: file))!)
            parameters = NWParameters(tls: tls)
        } else {
            parameters = .tcp
        }
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        let (states, state) = AsyncStream<NWListener.State>.makeStream()
        listener.stateUpdateHandler = { state.yield($0) }
        listener.newConnectionHandler = { [weak self] connection in
            self?.opened.withLock { $0 += 1 }
            connection.start(queue: .global())
            self?.read(connection, "")
        }
        listener.start(queue: .global())
        for await now in states {
            if case .ready = now { break }
            if case .failed(let error) = now { throw error }
        }
    }

    private func trickle(_ connection: NWConnection, _ next: String) {
        connection.send(content: Data(next.utf8), completion: .contentProcessed { [weak self] error in
            guard let self, error == nil else { return connection.cancel() }
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) { self.trickle(connection, "x") }
        })
    }

    private func read(_ connection: NWConnection, _ sofar: String) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, _ in
            let all = sofar + String(decoding: data ?? Data(), as: UTF8.self)
            let parts = all.components(separatedBy: "\r\n\r\n")
            let length = parts[0].lowercased().components(separatedBy: "content-length: ").dropFirst().first
                .flatMap { Int($0.prefix { $0.isNumber }) } ?? 0
            guard let self else { return connection.cancel() }
            guard parts.count > 1, parts[1].utf8.count >= length else {
                if done { connection.cancel() } else { self.read(connection, all) }
                return
            }
            self.requests.withLock { $0.append(all) }
            let head = self.head.withLock { $0 }
            if self.trickles {
                return self.trickle(connection, "HTTP/1.1 \(head)\r\nContent-Length: 100000\r\n\r\n")
            }
            let last = self.keeps ? "" : "Connection: close\r\n"
            connection.send(
                content: Data("HTTP/1.1 \(head)\r\nContent-Length: 0\r\n\(last)\r\n".utf8),
                completion: .contentProcessed { [weak self] _ in
                    if let self, self.keeps { self.read(connection, "") } else { connection.cancel() }
                })
        }
    }
}
