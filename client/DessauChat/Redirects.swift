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
          let location = response.value(forHTTPHeaderField: "Location")
    else { return nil }
    let target = URL(string: location, relativeTo: response.url).flatMap(origin(of:))
    if let target, target == response.url.flatMap(origin(of:)) {
        return "This server answers at a different path. Check the server address in Settings."
    }
    guard let target, target.count <= longestAddress else {
        return "This server points to another address instead of answering, and Dessau Chat does not follow it."
    }
    return "This server points to \(target) instead of answering. Dessau Chat does not follow it; "
        + "if you trust that address, enter it in Settings."
}

/// Scheme, host and port alone: a path or a user name in the address is the
/// server's own text, and none of it helps a person decide. The host stays
/// percent-encoded, so it cannot carry a line break or a hidden character.
nonisolated private func origin(of url: URL) -> String? {
    guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = url.host(percentEncoded: true)?.lowercased(), !host.isEmpty
    else { return nil }
    let shown = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
    return "\(scheme)://\(shown)" + (url.port.map { ":\($0)" } ?? "")
}
