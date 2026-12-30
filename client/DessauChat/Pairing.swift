import Foundation
import Security
import CryptoKit
import os

// MARK: - Pairing
//
// Pairing gives this client an identity of its own on one Dessau server
// (adr-2609182357322050). The client makes a keypair the private half of which
// never leaves the device, the server signs it a certificate, and from then on
// every request proves itself with that key over TLS. The API key is never
// typed on a paired client.
//
// Three things here are load-bearing and were measured before they were
// written (the spike of 2026-09-19, recorded in the shipping spec):
//
//  1. `SecKeyCopyExternalRepresentation` returns an X9.63 point, NOT a
//     SubjectPublicKeyInfo. The server hashes the SPKI, so the fixed 26-byte
//     P-256 header is prepended on this side. Without it pairing appears to
//     succeed and every later connection fails.
//  2. The identity is found by `kSecAttrApplicationLabel` — the key's own
//     public-key hash — and never by a label we chose: the macOS file keychain
//     overwrites a certificate's `kSecAttrLabel` with its common name, so a
//     chosen label does not survive `SecItemAdd`.
//  3. The Secure Enclave is attempted and not assumed. Under the signature
//     this app ships with, `SecKeyCreateRandomKey` with
//     `kSecAttrTokenIDSecureEnclave` fails with `errSecMissingEntitlement`
//     (-34018), so the fallback is a permanent Keychain key. A build signed
//     with a provisioning profile takes the Enclave path without any other
//     change. That status is the whole of the fallback: any other refusal
//     stops pairing rather than quietly making a software key.

/// The fixed DER header of a P-256 SubjectPublicKeyInfo, which turns the X9.63
/// point the Security framework hands back into the structure the server hashes.
nonisolated private let p256SPKIHeader: [UInt8] = [
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02,
    0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
    0x42, 0x00,
]

/// `base64(sha256(DER SubjectPublicKeyInfo))` — RFC 7469, and the one
/// identifier the client and the server both name a key by.
nonisolated func spkiFingerprint(_ spki: Data) -> String {
    Data(SHA256.hash(data: spki)).base64EncodedString()
}

/// The SubjectPublicKeyInfo of a public key the Security framework holds.
nonisolated func spkiOf(_ key: SecKey) -> Data? {
    guard let point = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return nil }
    var spki = Data(p256SPKIHeader)
    spki.append(point)
    return spki
}

/// What this client knows about a server it has paired with.
///
/// The pinned fingerprint is the one the TLS handshake presented, never the one
/// the pairing answer or a Bonjour record carried: those arrive over channels
/// anything on the network can answer on, and a pin taken from one pins
/// whatever the loudest answer said.
struct PairedServer: Codable, Equatable {
    /// The plain origin this client paired through, which is how a stored
    /// pairing is matched to the server in front of the user.
    var origin: String
    /// The port paired requests go to.
    var tlsPort: Int
    /// The server's key, as this client saw it at a handshake it made.
    var pinnedSPKI: String
    /// The name this client gave itself, shown beside the fingerprint so it can
    /// be found on the server's own list.
    var name: String
    /// This client's own key, so its row on the panel can be recognised.
    var clientSPKI: String
    /// The certificate this server minted, as base64 DER, kept so that
    /// forgetting the pairing can remove it from the keychain again.
    var leafDER: String = ""

    /// The base this client's requests go to once paired.
    var httpsBase: String? {
        guard let url = URL(string: origin), let host = url.host, tlsPort > 0 else { return nil }
        return "https://\(host):\(tlsPort)"
    }
}

/// The Keychain items pairing owns: the private key, the server-minted
/// certificate, and the record of what was paired.
///
/// The record is in the Keychain rather than in `UserDefaults` for the reason
/// the API key already is: a preferences plist is rewritable by anything
/// running as the user, and a pin anything can rewrite is not a pin.
enum PairingStore {
    private static let service = "sh.intentdriven.dessau.chat"
    private static let account = "pairedServer"
    nonisolated private static let keyTag = Data("sh.intentdriven.dessau.chat.pairing".utf8)

    /// Whether the key this client holds is in the Secure Enclave.
    ///
    /// Recorded and reported rather than assumed: an app that says
    /// "hardware-backed" when it silently fell back is wrong in the one place
    /// this feature sells itself.
    private(set) static var keyIsInSecureEnclave = false

    /// Where this store says which kind of key it made. Which key a device
    /// holds is a thing to be read afterwards rather than inferred from the
    /// signature it was built with.
    nonisolated private static let logger = Logger(subsystem: "sh.intentdriven.dessau.chat", category: "pairing")

    // MARK: the record

    static func read() -> PairedServer? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data,
              let paired = try? JSONDecoder().decode(PairedServer.self, from: data)
        else { return nil }
        return paired
    }

    static func write(_ paired: PairedServer) {
        guard let data = try? JSONEncoder().encode(paired) else { return }
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        if SecItemUpdate(baseQuery as CFDictionary, attrs as CFDictionary) == errSecItemNotFound {
            var add = baseQuery
            add.merge(attrs) { _, new in new }
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    /// Forget a pairing: the record, the certificate and the key.
    ///
    /// The certificate goes first and it goes by its bytes. Leaving it behind
    /// was the defect iss-2609190100217781 records: it was added with no tag of
    /// its own, so a delete keyed on the tag missed it and every pairing left
    /// one more certificate in the person's keychain for ever.
    static func forget() {
        if let leaf = read()?.leafDER, let der = Data(base64Encoded: leaf) {
            removeLeaf(der)
        }
        SecItemDelete(baseQuery as CFDictionary)
        SecItemDelete([
            kSecClass as String: kSecClassIdentity,
            kSecAttrApplicationTag as String: keyTag,
        ] as CFDictionary)
        SecItemDelete([
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag,
        ] as CFDictionary)
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    // MARK: the keypair

    /// Make this client's keypair, attempting the Secure Enclave first.
    ///
    /// One code path and two attempt dictionaries, so a build signed with a
    /// provisioning profile takes the Enclave without a second design and this
    /// one still works without it.
    ///
    /// The fallback is for ONE condition. The spike of 2026-09-19 measured
    /// `errSecMissingEntitlement` (-34018): the Enclave key is made and only
    /// the Keychain add is refused, for want of a `keychain-access-groups`
    /// entitlement an ad-hoc signature cannot carry. Every other refusal is a
    /// different thing, and taking the fallback for it would hand this device a
    /// software key while the app went on reporting a hardware one. So the
    /// CFError is read, the fallback is taken for that status alone, and
    /// anything else is thrown to the person pairing (iss-2609190200098392).
    ///
    /// The code is what is matched and the domain is not: Security hands back
    /// the OSStatus as the CFError's code, and no second reading of -34018 is
    /// in play here.
    static func makeKey() throws -> SecKey {
        // Start clean: a key left from an earlier pairing would be found by the
        // identity query and presented instead of the new one.
        SecItemDelete([kSecClass as String: kSecClassKey, kSecAttrApplicationTag as String: keyTag] as CFDictionary)
        // And clean about what was made, before anything is. The claim is only
        // ever raised by the Enclave attempt returning a key: a path that
        // throws leaves no key behind and must leave no claim to one either.
        keyIsInSecureEnclave = false

        var privateAttrs: [String: Any] = [
            kSecAttrIsPermanent as String: true,
            kSecAttrApplicationTag as String: keyTag,
        ]
        // .privateKeyUsage alone, deliberately. A presence flag would put a
        // biometric prompt inside a TLS handshake running on URLSession's own
        // queue, with no reason string and nowhere to draw it.
        //
        // A nil access control is refused rather than stepped past
        // (iss-2609190207534043). It is an Enclave attempt that failed, and it
        // failed for something that is NOT the missing entitlement — the one
        // condition the spike measured and the only one the fallback is for.
        // Falling through here would hand the device a software key with
        // nothing said, which is the silent downgrade the Enclave path was
        // narrowed to prevent.
        var accessError: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, [.privateKeyUsage], &accessError)
        else {
            let why = (accessError?.takeRetainedValue()).map { ($0 as Error).localizedDescription }
                ?? "it gave no reason"
            logger.error("this device would not make an access control for the pairing key: \(why, privacy: .public)")
            throw PairingError.keyRefused(
                "This device would not guard a pairing key in its Secure Enclave: \(why)")
        }
        privateAttrs[kSecAttrAccessControl as String] = access
        let enclave: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: privateAttrs,
        ]
        var enclaveError: Unmanaged<CFError>?
        if let key = SecKeyCreateRandomKey(enclave as CFDictionary, &enclaveError) {
            keyIsInSecureEnclave = true
            logger.notice("pairing key made in the Secure Enclave")
            return key
        }
        let refusal = enclaveError?.takeRetainedValue()
        let status = refusal.map { CFErrorGetCode($0) }
        guard status == Int(errSecMissingEntitlement) else {
            let why = refusal.map { ($0 as Error).localizedDescription }
                ?? "it gave no reason"
            logger.error("the Secure Enclave refused this pairing key: \(why, privacy: .public)")
            throw PairingError.keyRefused(
                "This device's Secure Enclave would not make a key for pairing: \(why)")
        }
        logger.notice(
            "the Secure Enclave is closed to this build's signature (errSecMissingEntitlement); pairing with a permanent Keychain key instead")
        privateAttrs.removeValue(forKey: kSecAttrAccessControl as String)
        let ordinary: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecPrivateKeyAttrs as String: privateAttrs,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateRandomKey(ordinary as CFDictionary, &error) else {
            let why = (error?.takeRetainedValue()).map { ($0 as Error).localizedDescription }
                ?? "it gave no reason"
            logger.error("this device would not make a pairing key: \(why, privacy: .public)")
            throw PairingError.keyRefused("This device would not make a key for pairing: \(why)")
        }
        logger.notice("pairing key made as a permanent Keychain key, outside the Secure Enclave")
        return key
    }

    /// Store the certificate the server minted so the Keychain can form the
    /// identity from it and the key already there.
    ///
    /// The DER is kept beside the pairing record, because it is the only way to
    /// remove the certificate again: the macOS file keychain overwrites a
    /// certificate's chosen label with its common name, so a label this app
    /// picked does not survive the add and cannot be used to find it. Deleting
    /// by kSecValueRef, from the bytes, is what works.
    static func store(leaf der: Data) -> Bool {
        guard let cert = SecCertificateCreateWithData(nil, der as CFData) else { return false }
        let status = SecItemAdd([
            kSecClass as String: kSecClassCertificate,
            kSecValueRef as String: cert,
        ] as CFDictionary, nil)
        return status == errSecSuccess || status == errSecDuplicateItem
    }

    /// Remove a certificate this app stored, by the bytes it stored.
    static func removeLeaf(_ der: Data) {
        guard let cert = SecCertificateCreateWithData(nil, der as CFData) else { return }
        SecItemDelete([
            kSecClass as String: kSecClassCertificate,
            kSecValueRef as String: cert,
        ] as CFDictionary)
    }

    /// This client's identity, if it has one.
    ///
    /// Found through the key's own `kSecAttrApplicationLabel`, which is the
    /// hash of its public key: a label we chose does not survive a certificate
    /// add on the macOS file keychain, where the common name replaces it.
    nonisolated static func identity() -> SecIdentity? {
        var attrs: CFTypeRef?
        guard SecItemCopyMatching([
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag,
            kSecReturnAttributes as String: true,
        ] as CFDictionary, &attrs) == errSecSuccess,
            let applicationLabel = (attrs as? [String: Any])?[kSecAttrApplicationLabel as String] as? Data
        else { return nil }

        var out: CFTypeRef?
        guard SecItemCopyMatching([
            kSecClass as String: kSecClassIdentity,
            kSecAttrApplicationLabel as String: applicationLabel,
            kSecReturnRef as String: true,
        ] as CFDictionary, &out) == errSecSuccess, let found = out else { return nil }
        return (found as! SecIdentity)
    }
}

/// Whose certificate a session accepts. It is fixed when the session is made and
/// never changes: a session asks its delegate only when a handshake raises a
/// challenge, so a server accepted once is not judged again while a connection
/// stays open or a TLS session is resumed.
nonisolated enum ServerTrust: Sendable {
    /// What this device trusts, as in a browser: a server not paired with.
    case system
    /// This key and no other: the paired server.
    case pinned(String)
    /// Whatever the server presents: the one moment of trust in this design, and
    /// the moment the docs page is about. Only for `ServerConnections.learnKey`.
    case learning
}

/// The URLSession delegate that makes a paired connection what it claims to be.
///
/// Two challenges, and the first is the one App Transport Security cannot
/// answer. ATS pinning cannot LOOSEN trust, so `NSPinnedDomains` can never
/// accept a self-signed leaf; the delegate route is the sanctioned one, and the
/// SPKI comparison is the gate. For the paired server the system's own trust
/// evaluation is never consulted — it would refuse this certificate in any case,
/// and a design that asked it and then ignored the answer would be a check
/// nobody could read. For any other server it is the only judge.
///
/// The learned key is written from URLSession's own queue and read from the app,
/// so it is behind a lock rather than on an actor: the delegate has to answer
/// synchronously, and a hop to the main actor inside a TLS handshake is a hang
/// waiting for a busy app.
nonisolated final class PinningDelegate: NSObject, URLSessionDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let trust: ServerTrust
    private let lock = NSLock()
    private var _learnedSPKI: String?

    init(_ trust: ServerTrust) { self.trust = trust }

    /// The key a `learning` session was shown, or nil when it made no handshake.
    var learnedSPKI: String? { lock.withLock { _learnedSPKI } }

    /// Keep the first key shown, and refuse a second one that differs: the key
    /// learned has to be the key of the server that answered.
    private func learns(_ presented: String) -> Bool {
        lock.withLock {
            if _learnedSPKI == nil { _learnedSPKI = presented }
            return _learnedSPKI == presented
        }
    }

    /// The one place a session is made, so that this delegate answers for all of
    /// them. No response is cached: the system would otherwise hold on to a
    /// permanent redirect and answer from it after the server has dropped it.
    ///
    /// A limit ends each request that many seconds after it began, whatever the
    /// server does. A request's own timeout does not: it starts over with every
    /// byte that arrives.
    func makeSession(limit: TimeInterval? = nil) -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = nil
        if let limit { configuration.timeoutIntervalForResource = limit }
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }

    /// No redirect is followed, from any server. Followed, a 307 or 308 repeats
    /// the request with its body, so the conversation would go to a host the
    /// person never chose. A Dessau server has no need of one. Answering nil
    /// hands the redirect back as the response, which `refusedRedirect` words.
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    /// The same answer for the same challenge put the other way: for a streamed
    /// request that opens a session's first connection, the system asks here and
    /// never below, and without this it would judge the paired server itself.
    func urlSession(
        _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        // A server this client is not paired with is the system's to judge, and
        // is not shown the certificate that names this device to the paired one.
        if case .system = trust {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        switch challenge.protectionSpace.authenticationMethod {
        case NSURLAuthenticationMethodServerTrust:
            guard let presentedTrust = challenge.protectionSpace.serverTrust,
                  let chain = SecTrustCopyCertificateChain(presentedTrust) as? [SecCertificate],
                  // The far end chooses what it sends, including nothing.
                  let leaf = chain.first,
                  let key = SecCertificateCopyKey(leaf),
                  let spki = spkiOf(key)
            else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            let presented = spkiFingerprint(spki)
            // A certificate that is not the pinned one is a refusal, and never
            // an offer to pair again: re-pairing on a mismatch is the attacker's
            // own recovery path.
            let accepted = switch trust {
            case .system: false
            case .pinned(let pinned): presented == pinned
            case .learning: learns(presented)
            }
            if accepted {
                completionHandler(.useCredential, URLCredential(trust: presentedTrust))
            } else {
                completionHandler(.cancelAuthenticationChallenge, nil)
            }

        case NSURLAuthenticationMethodClientCertificate:
            guard let identity = PairingStore.identity() else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            completionHandler(.useCredential,
                              URLCredential(identity: identity, certificates: nil, persistence: .forSession))

        default:
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

/// The sessions this client's requests go through: one for the paired server,
/// and one for every other. They share no connection, so what one accepted is
/// worth nothing to the other.
final class ServerConnections {
    /// For a server this client is not paired with.
    let open = PinningDelegate(.system).makeSession()
    /// For the paired server, or nil without a pairing.
    private(set) var paired: URLSession?

    /// Counts the pairings begun and the changes of the key held to.
    private var turn = 0

    init(pin: String?) { hold(to: pin) }

    /// Begin a pairing, which gives up any other still waiting for its server.
    func beginPairing() -> Int {
        turn += 1
        return turn
    }

    /// Whether this pairing may still be finished: no other has begun since, and
    /// none was finished or forgotten. A server that holds back its answer could
    /// otherwise replace a key the person has compared in the meantime.
    func mayFinish(_ pairing: Int) -> Bool { pairing == turn }

    /// Hold to this key from now on, or to none when a pairing is forgotten. A
    /// new session every time: the old one still has connections made under the
    /// old key. It finishes what it is doing and is closed a little later, not
    /// at once: a request that has just picked it may not have started, and the
    /// system answers a request on a closed session by ending the app.
    func hold(to pin: String?) {
        turn += 1
        if let old = paired {
            Task {
                try? await Task.sleep(for: .seconds(10))
                old.finishTasksAndInvalidate()
            }
        }
        paired = pin.map { PinningDelegate(.pinned($0)).makeSession() }
    }

    /// The key the server at this address presents to a handshake made for the
    /// purpose, or nil when it does not answer. The session is made for this one
    /// request and thrown away with its connections, so accepting the server
    /// here lets nothing else through, whether or not the pairing is finished.
    static func learnKey(from probe: URL, limit: TimeInterval = 30) async -> String? {
        let learner = PinningDelegate(.learning)
        let session = learner.makeSession(limit: limit)
        defer { session.invalidateAndCancel() }
        guard let (_, response) = try? await session.data(from: probe), response is HTTPURLResponse
        else { return nil }
        return learner.learnedSPKI
    }
}

/// The sentence for a request the system stopped over the server's certificate,
/// or nil for any other failure. A paired server that shows the wrong key fails
/// differently and is not told as this, which would advise pairing with it.
nonisolated func refusedCertificate(_ error: Error) -> String? {
    switch (error as? URLError)?.code {
    case .serverCertificateUntrusted, .serverCertificateHasUnknownRoot,
         .serverCertificateHasBadDate, .serverCertificateNotYetValid:
        return "This device does not trust that server's certificate, so nothing was sent. "
            + "Something else may be answering in the server's place. If it is your own Dessau server, "
            + "enter its ordinary http address, pair with it in Settings, and compare the key shown there "
            + "with the one on its control panel."
    default:
        return nil
    }
}

/// What the pairing call sends and what comes back.
struct PairRequest: Encodable {
    let name: String
    let public_key: String
}

struct PairAnswer: Decodable {
    let leaf: String
    /// The server's own fingerprint, FOR DISPLAY. It arrives over the plain
    /// port, so it is not what this client pins.
    let fingerprint: String
    let tls_port: Int
    let name: String
}

enum PairingError: LocalizedError {
    case noKey
    /// A key could not be made, and the Security framework said why. Distinct
    /// from `noKey`, which is the case with nothing to report: this one carries
    /// this client's own sentence with the framework's reason quoted inside it,
    /// so a refused Secure Enclave is shown rather than worked around.
    case keyRefused(String)
    case badAnswer
    case refused(String)
    case noHandshake
    /// The address changed, or another pairing took this one's place.
    case overtaken

    var errorDescription: String? {
        switch self {
        case .noKey: return "This device would not make a key for pairing."
        case .keyRefused(let why): return why
        case .badAnswer: return "That server answered the pairing request with something this client cannot use."
        case .refused(let why): return why
        case .noHandshake: return "This client could not reach that server over its secure port."
        case .overtaken: return "The server address or the pairing changed before this pairing was finished, so it was not kept."
        }
    }
}
