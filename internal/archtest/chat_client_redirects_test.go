package archtest_test

import (
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// The chat client never follows a redirect (iss-2612302115562594): URLSession
// does so by itself, and on a 307 or 308 the conversation went with the request
// to a host nobody chose. The client has no test target of its own, so a Swift
// main asks stand-in servers through the app's own session. These tests are how
// that check reaches CI: one runs it, one holds the client to that session, and
// one holds it to telling the person.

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

// otherWayOut matches the likely Swift spellings that would send a request past
// the session's delegate: the shared session by name, a session inferred from a
// declared type or a `session:` label, and a delegate handed to one task. It
// reads lines, not Swift, so a spelling spread over lines or hidden behind an
// alias gets past it. The one line that makes the session names a delegate too,
// and is held to its own rule below.
var otherWayOut = regexp.MustCompile(
	`URLSession\s*\.\s*shared|URLSession\??\s*=\s*\.|session:\s*\.|\.delegate\s*=[^=]|\bdelegate:`)

// madeSession matches a session being made by name.
var madeSession = regexp.MustCompile(`URLSession\s*(\.\s*init\s*)?\(`)

// TestChatClientHasOneSession holds the client to the session whose delegate
// refuses redirects: another one would follow them.
func TestChatClientHasOneSession(t *testing.T) {
	for _, bad := range []string{
		"URLSession.shared.data(for: r)", "let s: URLSession = .shared", "var s: URLSession? = .init(configuration: c)",
		"try await session.data(for: r, delegate: other)", `session.data(for: request("/x")!, delegate: d)`,
		"session.data(for: r, delegate: self)", "ServerBackend(base: b, session: .shared)", "task.delegate = d",
	} {
		if !otherWayOut.MatchString(bad) {
			t.Errorf("the check does not see %q", bad)
		}
	}
	for _, made := range []string{"URLSession(configuration: c)", "URLSession.init(configuration: c)"} {
		if !madeSession.MatchString(made) {
			t.Errorf("the check does not see %q", made)
		}
	}

	var made []string
	for name, src := range clientSources(t, repoRootDir(t)) {
		for _, line := range strings.Split(src, "\n") {
			line = strings.TrimSpace(line)
			if strings.HasPrefix(line, "//") {
				continue
			}
			if madeSession.MatchString(line) {
				made = append(made, name+": "+line)
			} else if otherWayOut.MatchString(line) {
				t.Errorf("client/DessauChat/%s sends a request past the delegate that refuses redirects: %s", name, line)
			}
		}
	}
	if len(made) != 1 || !strings.HasPrefix(made[0], "Pairing.swift: ") || !strings.Contains(made[0], "delegate: self") {
		t.Errorf("the client makes these URL sessions, want only the one PinningDelegate.makeSession makes: %q", made)
	}
}

// TestChatClientTellsOfARefusedRedirect holds the three places that show a
// server's refusal to saying where a redirect pointed. Without it a person sees
// a bare "HTTP 307" and cannot know what to do.
func TestChatClientTellsOfARefusedRedirect(t *testing.T) {
	sources := clientSources(t, repoRootDir(t))
	for name, want := range map[string]int{
		"Backends.swift":   1, // the reply
		"DessauChat.swift": 2, // connecting, and pairing
	} {
		if got := strings.Count(sources[name], "refusedRedirect(http) ??"); got != want {
			t.Errorf("client/DessauChat/%s tells of a refused redirect in %d places, want %d", name, got, want)
		}
	}
}
