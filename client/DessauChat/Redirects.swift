// What this client says when a server answers with another address.
//
// The client never follows one. URLSession repeats the request at the new
// address by itself, and on a 307 or 308 that includes the body: a conversation
// typed for one trusted server went to another, with nothing on screen to say
// so (iss-2612302115562594). `PinningDelegate` refuses every redirect, so the
// redirect itself comes back as the response, and this is how it is told.
//
// It imports no UI, so `swiftc` compiles it with the delegate and the main in
// client/tests/ and checks both against local stand-in servers.

import Foundation

/// The longest address shown. The server chose the text, so it may not fill
/// the window with it.
nonisolated private let longestAddress = 100

/// The sentence for a response that is a redirect, or nil for any other.
nonisolated func refusedRedirect(_ response: HTTPURLResponse) -> String? {
    guard (300..<400).contains(response.statusCode),
          let location = response.value(forHTTPHeaderField: "Location"), !location.isEmpty
    else { return nil }
    let target = URL(string: location, relativeTo: response.url).flatMap(Server.init)
    if let target, target == response.url.flatMap(Server.init) {
        return "This server answers at a different path. Check the server address in Settings."
    }
    guard let shown = target?.shown, shown.count <= longestAddress else {
        return "This server points to another address instead of answering, and Dessau Chat does not follow it."
    }
    return "This server points to \(shown) instead of answering. Dessau Chat does not follow it; "
        + "if you trust that address, enter it in Settings."
}

/// Scheme, host and port alone: a path or a user name in the address is the
/// server's own text, and none of it helps a person decide. The port is always
/// known, so one server is not taken for two when only one side writes it.
nonisolated private struct Server: Equatable {
    let scheme: String
    let host: String
    let port: Int

    init?(_ url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
              let scheme = parts.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = parts.encodedHost?.lowercased(), !host.isEmpty
        else { return nil }
        // A port that is written and cannot be read is not the scheme's own.
        if parts.port == nil, let written = parts.rangeOfPort, !written.isEmpty { return nil }
        self.scheme = scheme
        self.host = host
        port = parts.port ?? Self.ownPort(scheme)
    }

    private static func ownPort(_ scheme: String) -> Int { scheme == "https" ? 443 : 80 }

    /// The address as a person may read it, or nil when the host is not made
    /// only of the characters a host name or an IP address needs. The chat
    /// shows the sentence as Markdown, where a legal host such as `*a&rlm;b*`
    /// could dress itself up as another address.
    var shown: String? {
        if host.hasPrefix("[") {
            let inner = host.dropFirst().dropLast()
            guard host.hasSuffix("]"), inner.contains(":"), inner.allSatisfy("0123456789abcdef:.".contains)
            else { return nil }
        } else {
            guard host.allSatisfy("abcdefghijklmnopqrstuvwxyz0123456789.-".contains) else { return nil }
        }
        return "\(scheme)://\(host)" + (port == Self.ownPort(scheme) ? "" : ":\(port)")
    }
}
