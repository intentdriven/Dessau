package archtest_test

import (
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// TestChatClientChecksCertificates runs client/tests/certificates.sh. A client
// that is not paired leaves the server's certificate to the system, and one that
// is pairing takes only the address it pairs with at its word. Without Xcode's
// Swift toolchain there is nothing to compile with, and the test says it skipped
// rather than passing on an empty run.
func TestChatClientChecksCertificates(t *testing.T) {
	root := repoRootDir(t)
	if _, err := exec.LookPath("xcrun"); err != nil {
		t.Skip("SKIPPED, NOT PASSED: xcrun is not on PATH, so the client's check of certificates was not compiled or run")
	}
	if out, err := exec.Command("xcrun", "--find", "swiftc").CombinedOutput(); err != nil {
		t.Skipf("SKIPPED, NOT PASSED: no Swift toolchain (xcrun --find swiftc: %v: %s), "+
			"so the client's check of certificates was not compiled or run", err, strings.TrimSpace(string(out)))
	}
	script := filepath.Join(root, "client", "tests", "certificates.sh")
	out, err := exec.Command("bash", script).CombinedOutput()
	t.Logf("client/tests/certificates.sh:\n%s", out)
	if err != nil {
		t.Fatalf("the client does not check certificates as it should (%v); see the output above", err)
	}
}

// TestChatClientTellsOfARefusedCertificate holds the connection status to naming
// the certificate, and a reply stopped over it too. "Could not reach" sends a
// person looking for a server that is there.
func TestChatClientTellsOfARefusedCertificate(t *testing.T) {
	app := clientSources(t, repoRootDir(t))["DessauChat.swift"]
	if !strings.Contains(app, "status = refusedCertificate(error)") {
		t.Error("connecting does not say when it is the server's certificate that was refused")
	}
	if !strings.Contains(app, "let why = refusedCertificate(error)") {
		t.Error("a reply stopped over the server's certificate says only what the system says")
	}
}

// TestChatClientTrustsAnUnknownCertificateInOnePlace holds the session that
// accepts anything to the one function that throws it away, and the paired
// session to the paired server.
func TestChatClientTrustsAnUnknownCertificateInOnePlace(t *testing.T) {
	src := clientSources(t, repoRootDir(t))
	var all strings.Builder
	for _, body := range src {
		all.WriteString(body)
	}
	if got := strings.Count(all.String(), "PinningDelegate(.learning)"); got != 1 {
		t.Errorf("a session that accepts any certificate is made in %d places, want only ServerConnections.learnKey", got)
	}
	learn, ok := swiftFunctionBody(src["Pairing.swift"], "static func learnKey(from probe: URL, limit: TimeInterval = 30) async -> String? {")
	if !ok || !strings.Contains(learn, "PinningDelegate(.learning)") || !strings.Contains(learn, "learner.makeSession(limit: limit)") ||
		!strings.Contains(learn, "defer { session.invalidateAndCancel() }") {
		t.Error("the session that accepts any certificate is not limited in time and thrown away with the function that makes it")
	}
	app := src["DessauChat.swift"]
	if !strings.Contains(app, "private var session: URLSession { (pairedHere ? connections.paired : nil) ?? connections.open }") ||
		strings.Count(app, "connections.paired") != 1 {
		t.Error("the paired session is used for something other than the paired server")
	}
}

// TestPairingKeepsToTheServerItBeganWith holds a pairing to one address and one
// turn from start to finish. A server that answers late could otherwise have its
// own port probed under the name of the server the person has gone back to, or
// replace the key of a newer pairing. client/tests/certificates.sh checks the
// turns and the time limit themselves.
func TestPairingKeepsToTheServerItBeganWith(t *testing.T) {
	app := clientSources(t, repoRootDir(t))["DessauChat.swift"]
	body, ok := swiftFunctionBody(app, "func pair(as name: String) async throws {")
	if !ok {
		t.Fatal("the client's pairing flow is gone")
	}
	// Each of these once, and in this order, but for the check, which comes
	// after each of the two waits.
	rest := body
	for _, step := range []string{
		"let origin = serverOrigin\n",
		"let pairing = connections.beginPairing()\n",
		"func overtaken() -> Bool { serverOrigin != origin || !connections.mayFinish(pairing) }\n",
		"PinningDelegate(.system).makeSession(limit: 30)\n",
		"await asking.data(for: req)\n",
		"guard !overtaken() else {",
		"PairingStore.store(leaf: der)",
		"PairedServer(origin: origin,",
		"await ServerConnections.learnKey(from: probe)",
		"guard !overtaken() else {",
		"connections.hold(to: presented)\n",
		"PairingStore.write(record)\n",
	} {
		_, after, found := strings.Cut(rest, step)
		if !found {
			t.Fatalf("pairing does not come to %q where it should", step)
		}
		rest = after
	}
	for text, want := range map[string]int{
		"serverOrigin": 2, "await ": 2, "connections.hold(": 1, "PairingStore.write(": 1, "PairingStore.store(": 1,
	} {
		if got := strings.Count(body, text); got != want {
			t.Errorf("pairing has %q %d times, want %d", text, got, want)
		}
	}
}
