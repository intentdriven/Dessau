// What the reply's way to the window promises, checked on its own:
// `client/tests/reply-stream.sh` compiles this with
// `client/DessauChat/ReplyStream.swift` and runs it. The client has no test
// target, so this is a main that prints each promise and exits non-zero when
// one is broken.
//
// The lateness it guards against is measured as counts, not seconds: how often
// the window is handed something, and whether the main actor asks for the bytes.
// A stopwatch would make the check depend on how busy the Mac is.

import Foundation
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

/// How many bytes the main actor asked for.
nonisolated final class Readers: Sendable {
    let onMain = Atomic<Int>(0)
}

/// Bytes that arrive in bursts.
nonisolated struct Bursts: AsyncSequence, Sendable {
    typealias Element = UInt8
    /// Each burst arrives at once; the pause comes before the next one.
    var bursts: [String]
    var pause: Duration = .zero
    /// Thrown after the last burst, when set.
    var failure: Broken? = nil
    /// Never ends after the last burst, as a stalled server does not. Stopped,
    /// it fails the way a cancelled URLSession may, not with the task's own
    /// error, so that a stop is told apart by the code under test.
    var stalls = false
    /// When set, each burst after the first waits for a word on it.
    var gate: AsyncStream<Void>? = nil
    var readers = Readers()

    struct Broken: Error {}

    struct Iterator: AsyncIteratorProtocol {
        let source: Bursts
        var burst = 0
        var bytes: [UInt8] = []
        var at = 0
        var gate: AsyncStream<Void>.Iterator?

        init(source: Bursts) {
            self.source = source
            gate = source.gate?.makeAsyncIterator()
        }

        // The loop passes the actor it runs on. Which thread this runs on
        // would not say it: a loop on the main actor leaves it and comes back
        // for every byte, and that round trip is the cost.
        mutating func next(isolation actor: isolated (any Actor)?) async throws -> UInt8? {
            if actor === MainActor.shared { source.readers.onMain.add(1, ordering: .relaxed) }
            while at == bytes.count {
                guard burst < source.bursts.count else {
                    if source.stalls {
                        do { try await Task.sleep(for: .seconds(60)) } catch { throw URLError(.cancelled) }
                    }
                    if let f = source.failure { throw f }
                    return nil
                }
                if burst > 0 {
                    if source.pause > .zero { try await Task.sleep(for: source.pause) }
                    _ = await gate?.next(isolation: actor)
                }
                bytes = Array(source.bursts[burst].utf8)
                burst += 1
                at = 0
            }
            defer { at += 1 }
            return bytes[at]
        }

        mutating func next() async throws -> UInt8? { try await next(isolation: nil) }
    }

    func makeAsyncIterator() -> Iterator { Iterator(source: self) }
}

nonisolated func frame(_ field: String, _ text: String) -> String {
    "data: {\"choices\":[{\"index\":0,\"delta\":{\"\(field)\":\"\(text)\"}}]}\n\n"
}

@main
enum ReplyStreamTests {
    static let parser = ReplyParser(loadingComment: ": loading")

    /// Neighbouring pieces joined: where one handover ends and the next begins
    /// is a matter of timing, and no check here may rest on it.
    static func joined(_ events: [ReplyEvent]) -> [ReplyEvent] {
        let all = ReplyBuffer()
        events.forEach(all.add)
        return all.take()
    }

    static func gather(_ bytes: Bursts, parser: ReplyParser = parser) async -> (events: [ReplyEvent], error: Error?) {
        var got: [ReplyEvent] = []
        do {
            try await deliverReply(from: bytes, through: parser) { got.append($0) }
            return (got, nil)
        } catch { return (got, error) }
    }

    static func main() async {
        var t = Checks()

        // A fast thinking model: many small chunks, all at once.
        let words = (0..<2000).map { " w\($0)" }
        let fast = Bursts(bursts: [words.map { frame("reasoning", $0) }.joined()
            + frame("content", "An") + frame("content", "swer") + "data: [DONE]\n\n"])
        let r = await gather(fast)
        t.check(r.error == nil, "a fast reply ends without an error")
        t.check(r.events.count < 100, "2,002 chunks reach the window as a few updates (\(r.events.count))")
        t.check(fast.readers.onMain.load(ordering: .relaxed) == 0, "no byte is asked for by the main actor")
        var thought = "", answer = "", late = false
        for e in r.events {
            switch e {
            case .reasoning(let s): thought += s; if !answer.isEmpty { late = true }
            case .text(let s, _): answer += s
            case .loading: break
            }
        }
        t.check(thought == words.joined(), "every word of the thinking arrives, in order")
        t.check(answer == "Answer" && !late, "the answer arrives whole, after the thinking")

        // A slow model: each word is shown when it comes, not held for the
        // next. The server says each word only once the last one was shown, so
        // a word held back would leave both waiting until the gate gives up.
        let clock = ContinuousClock()
        let (gate, shown) = AsyncStream<Void>.makeStream()
        let givingUp = Task {
            try await Task.sleep(for: .seconds(20))
            shown.finish()
        }
        var slowly: [ReplyEvent] = []
        let slow = Bursts(bursts: ["one ", "two ", "three"].map { frame("content", $0) }, gate: gate)
        try? await deliverReply(from: slow, through: parser) {
            slowly.append($0)
            shown.yield()
        }
        givingUp.cancel()
        t.check(slowly == ["one ", "two ", "three"].map { .text($0, replaces: false) },
                "a slow reply is handed over word by word, none held for the next (\(slowly.count))")

        // A flood while the window is busy is joined without copying what waits.
        let flood = ReplyBuffer()
        for _ in 0..<1_000_000 { flood.add(.reasoning("abcdefgh")) }
        t.check(flood.take() == [.reasoning(String(repeating: "abcdefgh", count: 1_000_000))],
                "a million waiting chunks are joined whole")

        // What the parser reads and ignores.
        let mixed = await gather(Bursts(bursts: [": loading\n\n:loading\n\n:\n\n: other\n\n",
            "data:{\"choices\":[{\"delta\":{\"reasoning_content\":\"hm\"}}]}\r\n\r\n", "data: not json\n\n",
            "event: x\n\n", frame("content", "hi"), "data: [DONE]\n\n", frame("content", "after the end")]))
        t.check(joined(mixed.events) == [.loading, .reasoning("hm"), .text("hi", replaces: false)],
                "comments, CRLF, both reasoning fields and the end of the stream are read as before")

        // A failure keeps what had arrived.
        let broken = await gather(Bursts(bursts: [frame("content", "half")], failure: .init()))
        t.check(broken.events == [.text("half", replaces: false)] && broken.error is Bursts.Broken,
                "a stream that breaks shows what had arrived, then the error")

        // The caps.
        let small = ReplyParser(loadingComment: ": loading", maxLineBytes: 80, maxTotalBytes: 400)
        let long = await gather(Bursts(bursts: ["data: " + String(repeating: "x", count: 200) + "\n",
                                                frame("content", "ok")]), parser: small)
        t.check(long.events == [.text("ok", replaces: false)] && long.error == nil,
                "an over-long line is dropped and the next one read")
        let endless = await gather(Bursts(bursts: [String(repeating: "x", count: 500)]), parser: small)
        t.check(endless.error is ReplyTooLong, "a response past the total cap is stopped")

        // Stop, pressed while a server says nothing more. The interval is long
        // enough that the second word is still waiting for its handover.
        var before: [ReplyEvent] = []
        let reply = Task {
            try await deliverReply(
                from: Bursts(bursts: ["so ", "far"].map { frame("content", $0) }, pause: .milliseconds(50), stalls: true),
                through: parser, every: .seconds(30)
            ) { before.append($0) }
        }
        try? await Task.sleep(for: .milliseconds(400))
        let stoppedAt = clock.now
        reply.cancel()
        let outcome = await reply.result
        var cancelled = false
        if case .failure(let e) = outcome { cancelled = e is CancellationError }
        t.check(cancelled && clock.now - stoppedAt < .seconds(5), "stopping ends a stalled reply at once, as a stop")
        t.check(joined(before) == [.text("so far", replaces: false)], "what arrived before the stop is kept")

        print("\(t.passed) passed, \(t.failures.count) failed")
        if !t.failures.isEmpty { exit(1) }
    }
}
