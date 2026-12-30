// What the client does when a server points it somewhere else, checked on its
// own: `client/tests/redirects.sh` compiles this with the app's own session
// delegate and runs it. The client has no test target, so this is a main that
// prints each promise and exits non-zero when one is broken.

import Foundation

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
        let session = PinningDelegate(.system).makeSession()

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

        // A permanent redirect is one the system would keep and answer from by
        // itself, telling a person about a redirect the server has dropped.
        for status in ["301 Moved", "308 Permanent"] {
            let server = try await StandIn(answering: "\(status)\r\nLocation: http://192.0.2.20/")
            let models = URLRequest(url: URL(string: server.address + "/v1/models")!, timeoutInterval: 10)
            _ = try await session.data(for: models)
            server.answer("200 OK")
            let (_, again) = try await session.data(for: models)
            t.check((again as? HTTPURLResponse)?.statusCode == 200, "\(status): once dropped, it is not told again")
        }

        t.check(refusedRedirect(answer(200, "http://192.0.2.20/")) == nil, "an answer is not a redirect")
        t.check(refusedRedirect(answer(304, nil)) == nil, "nor is a response that names no address")
        let path = refusedRedirect(answer(301, "/v1/other"))
        t.check(path?.contains("different path") == true, "another path on the same server is told as that")
        // Whatever the person typed is the same server, shown or not.
        for (asked, location) in [
            ("http://srv.example:80", "http://srv.example/x"), ("https://srv.example", "https://SRV.example:443/x"),
            ("http://my_mac:8080", "/login"), ("http://[fe80::1%25en0]:8080", "/login"),
        ] {
            let told = refusedRedirect(HTTPURLResponse(
                url: URL(string: asked + "/v1/models")!, statusCode: 301, httpVersion: nil,
                headerFields: ["Location": location])!)
            t.check(told?.contains("different path") == true, "\(location) from \(asked) is the same server")
        }
        t.check(refusedRedirect(answer(301, "")) == nil, "an empty address is none")
        let six = refusedRedirect(answer(307, "http://[2001:db8::1]:8080/"))
        t.check(six?.contains("http://[2001:db8::1]:8080 ") == true, "an IPv6 address is shown")
        // The chat shows this sentence as Markdown, and a host may hold its marks.
        for hostile in [
            "http://**alices-mac.local**&nbsp;&lpar;now&nbsp;at&nbsp;evil.example&rpar;/",
            "http://*a&rlm;b*.example/", "http://al_ices_-mac.local/", "http://al\u{200f}ice.local/",
            "http://[alices-mac.local]/", "http://evil.example:999999999999999999999999/", "http://[fe80::1%25en0]/",
        ] {
            let told = refusedRedirect(answer(307, hostile))
            t.check(told.map { $0.hasPrefix("This server points to another address") } == true,
                    "an address that is not plainly one is not shown: \(hostile)")
        }
        let lookalike = refusedRedirect(answer(307, "http://\u{430}lices-mac.local/"))
        t.check(lookalike?.contains("http://xn--") == true && lookalike?.contains("\u{430}") == false,
                "a letter of another alphabet shows as its plain coded form")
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
