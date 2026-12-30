package archtest_test

import (
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// The chat client never follows a redirect (iss-2612302115562594): URLSession
// does so by itself, and on a 307 or 308 the conversation went with the request
// to a host nobody chose. The client has no test target of its own, so a Swift
// main asks stand-in servers through the app's own session delegate. These two
// tests are how that check reaches CI: one runs it, the other holds every
// request of the client to that delegate.

// TestChatClientRefusesRedirects runs client/tests/redirects.sh. Without
// Xcode's Swift toolchain there is nothing to compile with, and the test says it
// skipped rather than passing on an empty run.
func TestChatClientRefusesRedirects(t *testing.T) {
	root := repoRootDir(t)
	if _, err := exec.LookPath("xcrun"); err != nil {
		t.Skip("SKIPPED, NOT PASSED: xcrun is not on PATH, so the client's refusal of redirects was not compiled or run")
	}
	if out, err := exec.Command("xcrun", "--find", "swiftc").CombinedOutput(); err != nil {
		t.Skipf("SKIPPED, NOT PASSED: no Swift toolchain (xcrun --find swiftc: %v: %s), "+
			"so the client's refusal of redirects was not compiled or run", err, strings.TrimSpace(string(out)))
	}
	script := filepath.Join(root, "client", "tests", "redirects.sh")
	out, err := exec.Command("bash", script).CombinedOutput()
	t.Logf("client/tests/redirects.sh:\n%s", out)
	if err != nil {
		t.Fatalf("the client does not refuse redirects as it should (%v); see the output above", err)
	}
}

// TestChatClientHasOneSession holds the client to the session whose delegate
// refuses redirects: a second one, or the shared one, would follow them.
func TestChatClientHasOneSession(t *testing.T) {
	made := 0
	for name, src := range clientSources(t, repoRootDir(t)) {
		for _, line := range strings.Split(src, "\n") {
			if strings.HasPrefix(strings.TrimSpace(line), "//") {
				continue
			}
			if strings.Contains(line, "URLSession.shared") {
				t.Errorf("client/DessauChat/%s uses URLSession.shared, which follows redirects", name)
			}
			if strings.Contains(line, "URLSession(") {
				made++
				if !strings.Contains(line, "delegate: pinning") {
					t.Errorf("client/DessauChat/%s makes a session without the delegate that refuses redirects: %s",
						name, strings.TrimSpace(line))
				}
			}
		}
	}
	if made != 1 {
		t.Errorf("the client makes %d URL sessions, want exactly 1", made)
	}
}
