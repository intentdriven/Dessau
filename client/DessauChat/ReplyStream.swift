// How a served reply gets from the network to the window without making the
// window late.
//
// A thinking model can stream several hundred small chunks a second. Read on
// the main actor, every byte of them waits for the main thread, and a window
// that redraws for each chunk falls further behind with every one: an answer
// the server finished in two seconds was shown many seconds later
// (iss-2612301516287826). So the bytes are read and parsed off the main actor,
// and what has arrived is handed over a few times a second, gathered.
//
// It imports no UI and names nothing of the app's, so `swiftc` compiles it
// with the main in client/tests/ and checks it without a device or a server.

import Foundation
import Synchronization

/// What a backend says while it answers.
nonisolated enum ReplyEvent: Equatable, Sendable {
    /// The server is loading the model; nothing has been generated yet.
    case loading
    /// Reply text. `replaces` says whether this is the whole text so far (the
    /// Mac's model streams snapshots) or a chunk to append (a server streams
    /// deltas).
    case text(String, replaces: Bool)
    /// A thinking model's reasoning, always a chunk to append.
    case reasoning(String)
}

/// One streamed chunk from /v1/chat/completions with stream=true.
nonisolated struct StreamChunk: Decodable {
    struct Choice: Decodable {
        struct Delta: Decodable {
            let content: String?
            let reasoning: String?
            let reasoning_content: String?
        }
        let delta: Delta
    }
    let choices: [Choice]
}

/// The response passed the size this client is willing to read.
nonisolated struct ReplyTooLong: LocalizedError {
    let limit: Int
    var errorDescription: String? { "Response exceeded \(limit >> 20) MB — stopped." }
}

/// Assembles SSE lines from raw bytes under hard caps, rather than through
/// bytes.lines: a hostile or broken server can stream an unbounded body with no
/// newline, and bytes.lines would buffer it without limit.
nonisolated struct ReplyParser {
    /// The load marker's text, without its colon and the space after it.
    private let loadingMarker: String
    private let maxLineBytes: Int
    private let maxTotalBytes: Int
    private var line: [UInt8] = []
    private var total = 0
    /// Whether the stream has said it is complete.
    private(set) var finished = false

    init(loadingComment: String, maxLineBytes: Int = 1 << 20, maxTotalBytes: Int = 64 << 20) {
        self.loadingMarker = ReplyParser.comment(loadingComment)
        self.maxLineBytes = maxLineBytes
        self.maxTotalBytes = maxTotalBytes
    }

    /// Takes one byte and returns what the line it ended says, if it ended one.
    mutating func feed(_ byte: UInt8) throws -> [ReplyEvent] {
        total += 1
        if total > maxTotalBytes { throw ReplyTooLong(limit: maxTotalBytes) }
        if byte == 0x0A { // LF: end of an SSE line
            defer { line.removeAll(keepingCapacity: true) }
            return String(bytes: line, encoding: .utf8).map { events(in: $0) } ?? []
        }
        // CR is ignored so CRLF is handled. Past the per-line cap, bytes are
        // dropped until the next newline rather than buffered without bound.
        if byte != 0x0D, line.count < maxLineBytes { line.append(byte) }
        return []
    }

    /// An SSE comment, stripped of its colon and the optional space after it.
    /// Both spellings of the loading marker are the same comment.
    private static func comment(_ line: String) -> String {
        String(line.dropFirst()).trimmingCharacters(in: .whitespaces)
    }

    private mutating func events(in line: String) -> [ReplyEvent] {
        // A line beginning with a colon is a comment, which the SSE format says
        // to ignore. Exactly one is not ignored: the load marker. A bare ":"
        // keep-alive passes without touching anything.
        if line.hasPrefix(":") {
            return ReplyParser.comment(line).hasPrefix(loadingMarker) ? [.loading] : []
        }
        guard line.hasPrefix("data:") else { return [] }
        var payload = String(line.dropFirst(5))
        if payload.hasPrefix(" ") { payload.removeFirst() }
        if payload == "[DONE]" {
            finished = true
            return []
        }
        guard let chunk = try? JSONDecoder().decode(StreamChunk.self, from: Data(payload.utf8)),
              let delta = chunk.choices.first?.delta else { return [] }
        var out: [ReplyEvent] = []
        if let c = delta.content, !c.isEmpty { out.append(.text(c, replaces: false)) }
        if let r = delta.reasoning ?? delta.reasoning_content, !r.isEmpty { out.append(.reasoning(r)) }
        return out
    }
}

/// What has arrived and has not been handed over. Neighbouring chunks of one
/// kind are joined, so the order of thinking and answering is kept. They are
/// joined in place: a server that floods small chunks while the window is busy
/// must not have every one of them copy all that is waiting.
nonisolated final class ReplyBuffer: Sendable {
    private enum Kind { case text(replaces: Bool), reasoning }

    private struct Waiting {
        var closed: [ReplyEvent] = []
        /// The piece still being added to: its kind and its words so far.
        var kind: Kind?
        var words = ""

        mutating func close() {
            switch kind {
            case .text(let replaces): closed.append(.text(words, replaces: replaces))
            case .reasoning: closed.append(.reasoning(words))
            case nil: break
            }
            kind = nil
            words = ""
        }

        mutating func open(_ next: Kind, _ first: String) {
            close()
            kind = next
            words = first
        }
    }

    private let waiting = Mutex(Waiting())

    func add(_ event: ReplyEvent) {
        waiting.withLock { w in
            switch (event, w.kind) {
            case (.text(let s, replaces: false), .text): w.words += s
            case (.reasoning(let s), .reasoning): w.words += s
            case (.text(let s, let whole), _): w.open(.text(replaces: whole), s)
            case (.reasoning(let s), _): w.open(.reasoning, s)
            case (.loading, _):
                w.close()
                if w.closed.last != .loading { w.closed.append(.loading) }
            }
        }
    }

    func take() -> [ReplyEvent] {
        waiting.withLock { w in
            w.close()
            defer { w = Waiting() }
            return w.closed
        }
    }
}

/// Reads a reply to its end off the main actor, ringing for each arrival.
@concurrent
nonisolated private func read<Bytes: AsyncSequence & Sendable>(
    _ bytes: Bytes, through parser: ReplyParser, into buffer: ReplyBuffer,
    ringing bell: AsyncStream<Void>.Continuation
) async throws where Bytes.Element == UInt8 {
    var parser = parser
    for try await byte in bytes {
        for event in try parser.feed(byte) {
            buffer.add(event)
            bell.yield()
        }
        if parser.finished { return }
    }
}

/// Hands a reply over as it arrives, at most once per `interval`: the first
/// words at once, and after them whatever has gathered since the last handover.
/// What arrived before a failure or a stop is handed over before it is thrown.
@MainActor
func deliverReply<Bytes: AsyncSequence & Sendable>(
    from bytes: Bytes, through parser: ReplyParser, every interval: Duration = .milliseconds(50),
    deliver: (ReplyEvent) -> Void
) async throws where Bytes.Element == UInt8 {
    let buffer = ReplyBuffer()
    // One ring is enough however many chunks arrive between two handovers, and
    // it is kept through the end or a stop, so the last of them is handed over.
    let (rings, bell) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask {
            defer { bell.finish() }
            try await read(bytes, through: parser, into: buffer, ringing: bell)
        }
        for await _ in rings {
            buffer.take().forEach(deliver)
            // Cut short by a stop, which the check below reports.
            try? await Task.sleep(for: interval)
        }
        try Task.checkCancellation()
        try await group.waitForAll()
    }
}
