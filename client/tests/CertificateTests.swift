// Whose certificate the client accepts, checked on its own:
// `client/tests/certificates.sh` compiles this with the app's own session
// delegate and runs it. The client has no test target, so this is a main that
// prints each promise and exits non-zero when one is broken.

import Foundation
import Security

private func fingerprint(of identity: SecIdentity) -> String {
    var certificate: SecCertificate?
    SecIdentityCopyCertificate(identity, &certificate)
    return spkiFingerprint(spkiOf(SecCertificateCopyKey(certificate!)!)!)
}

/// The status a server answered with, or the error that stopped the request.
/// A reply is streamed and everything else is not, and the system puts its
/// challenges to the delegate in different ways for the two.
private func ask(
    _ session: URLSession, _ address: String, streaming: Bool = false
) async -> (status: Int?, error: URLError.Code?) {
    var r = URLRequest(url: URL(string: address + "/v1/chat/completions")!)
    r.httpMethod = "POST"
    r.timeoutInterval = 10
    r.setValue("Bearer dummy-key", forHTTPHeaderField: "Authorization")
    r.httpBody = Data("a private conversation".utf8)
    do {
        let response = streaming ? try await session.bytes(for: r).1 : try await session.data(for: r).1
        return ((response as? HTTPURLResponse)?.statusCode, nil)
    } catch {
        return (nil, (error as? URLError)?.code)
    }
}

@main struct CertificateTests {
    static func main() async throws {
        var t = Checks()
        let one = try identity(at: CommandLine.arguments[1])
        let two = try identity(at: CommandLine.arguments[2])
        // Both keep their connections open, as a server would that hopes not to
        // be judged again.
        let server = try await StandIn(answering: "200 OK", as: CommandLine.arguments[1], keepingConnections: true)
        let other = try await StandIn(answering: "200 OK", as: CommandLine.arguments[2], keepingConnections: true)
        let plain = try await StandIn(answering: "200 OK")

        // Not paired: the system decides, and it trusts neither certificate.
        let client = ServerConnections(pin: nil)
        let unknown = await ask(client.open, server.address)
        t.check(unknown.status == nil, "not paired: a certificate nobody vouches for is refused")
        t.check(server.received.isEmpty, "not paired: that server was sent nothing")
        t.check(refusedCertificate(URLError(unknown.error ?? .unknown)) != nil, "not paired: the person is told it is the certificate")
        t.check(refusedCertificate(URLError(.cannotConnectToHost)) == nil, "a server that is not there is not told as that")
        t.check(client.paired == nil, "not paired: there is no session for a paired server")
        t.check(await ask(client.open, plain.address).status == 200, "not paired: an ordinary address works as before")

        // Learning a key accepts the server for that one request alone.
        let learned = await ServerConnections.learnKey(from: URL(string: server.address + "/health")!)
        t.check(learned == fingerprint(of: one), "pairing: the key learned is the one that server presented")
        t.check(server.received.count == 1, "pairing: it took one request")
        t.check(await ask(client.open, server.address).status == nil, "pairing not finished: the server is refused as before")
        let gone = await ServerConnections.learnKey(from: URL(string: "https://127.0.0.1:1/health")!)
        t.check(gone == nil, "pairing: a server that is not there teaches nothing")

        // Paired: the pinned key and nothing else.
        client.hold(to: learned)
        let paired = client.paired!
        let before = server.connections
        t.check(await ask(paired, server.address).status == 200, "paired: the server is let in")
        t.check(await ask(paired, server.address).status == 200, "paired: and again")
        t.check(server.connections == before + 1, "paired: over the connection it kept, so the next checks mean something")
        let wrong = await ask(paired, other.address)
        t.check(wrong.status == nil, "paired: another certificate is refused")
        t.check(refusedCertificate(URLError(wrong.error ?? .unknown)) == nil, "paired: which is never an advice to pair with it")
        t.check(await ask(client.open, server.address).status == nil, "paired: only the paired session accepts that key")

        // A second pairing that fails after its handshake leaves all of that.
        t.check(await ServerConnections.learnKey(from: URL(string: other.address + "/health")!) == fingerprint(of: two),
                "pairing anew: the other server's key is learned")
        t.check(other.received.count == 1, "pairing anew: with one request")
        t.check(await ask(paired, other.address).status == nil, "pairing given up: the pin in force still refuses the other server")
        t.check(await ask(client.open, other.address).status == nil, "pairing given up: and so does the system")
        t.check(other.received.count == 1, "pairing given up: it was sent nothing more")

        // Holding to another key, or to none, leaves no way back to the old one.
        client.hold(to: fingerprint(of: two))
        t.check(await ask(client.paired!, server.address).status == nil, "paired with another: the first server is refused")
        t.check(await ask(client.paired!, other.address).status == 200, "paired with another: which is let in")
        client.hold(to: nil)
        t.check(client.paired == nil, "forgotten: there is no session for a paired server")
        t.check(await ask(client.open, other.address).status == nil, "forgotten: the server is refused")

        // The first thing a new session is asked may be a reply.
        for pin in [one, two].map(fingerprint(of:)) {
            client.hold(to: pin)
            let (right, wrong) = pin == learned ? (server, other) : (other, server)
            let reply = await ask(client.paired!, right.address, streaming: true)
            t.check(reply.status == 200, "a reply first: the paired server is let in")
            client.hold(to: pin)
            let had = wrong.received.count
            let refused = await ask(client.paired!, wrong.address, streaming: true)
            t.check(refused.status == nil && wrong.received.count == had, "a reply first: another server is refused")
            t.check(refusedCertificate(URLError(refused.error ?? .unknown)) == nil, "a reply first: without advice to pair with it")
        }
        let fresh = await ask(ServerConnections(pin: nil).open, server.address, streaming: true)
        t.check(fresh.status == nil, "a reply first, not paired: the server is refused")
        t.check(refusedCertificate(URLError(fresh.error ?? .unknown)) != nil, "a reply first, not paired: the person is told why")

        // A second key while learning is not the server that answered.
        let learner = PinningDelegate(.learning)
        let learning = learner.makeSession()
        t.check(await ask(learning, server.address).status == 200, "learning: the first key is taken")
        t.check(await ask(learning, other.address).status == nil, "learning: a second one is refused")
        t.check(learner.learnedSPKI == learned, "learning: and the first is kept")

        // A pairing left waiting is given up once anything newer has happened.
        let waiting = client.beginPairing()
        t.check(client.mayFinish(waiting), "a pairing may be finished while nothing else happens")
        let newer = client.beginPairing()
        t.check(!client.mayFinish(waiting) && client.mayFinish(newer), "a newer pairing takes its place")
        client.hold(to: learned)
        t.check(!client.mayFinish(newer) && !client.mayFinish(waiting), "a finished one leaves none waiting")
        let forgotten = client.beginPairing()
        client.hold(to: nil)
        t.check(!client.mayFinish(forgotten), "nor does forgetting the pairing")

        // An answer that trickles in without end is not waited for.
        let slow = try await StandIn(answering: "200 OK", as: CommandLine.arguments[1], trickling: true)
        let slowPlain = try await StandIn(answering: "200 OK", trickling: true)
        let clock = ContinuousClock()
        let took = await clock.measure {
            let none = await ServerConnections.learnKey(from: URL(string: slow.address + "/health")!, limit: 1)
            t.check(none == nil && slow.received.count == 1, "an answer without end teaches no key")
            let ended = await ask(PinningDelegate(.system).makeSession(limit: 1), slowPlain.address)
            t.check(ended.error == .timedOut && slowPlain.received.count == 1, "an answer without end is a timeout")
        }
        t.check(took < .seconds(6), "and each is given up at its limit")

        // Forgetting a pairing in the moment a request starts. The system raises
        // an exception for a request on a session already closed, which would end
        // this program as it would the app.
        for _ in 1...20 {
            client.hold(to: learned)
            let session = client.paired!
            Task { client.hold(to: nil) }
            _ = await ask(session, server.address)
        }
        t.check(client.paired == nil, "forgetting as a request starts ends nothing")

        print("\(t.passed) passed, \(t.failures.count) failed")
        if !t.failures.isEmpty { exit(1) }
    }
}
