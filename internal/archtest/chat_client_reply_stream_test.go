package archtest_test

import (
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// A served reply is read off the client's main actor and handed to the window
// a few times a second (iss-2612301516287826): read byte by byte on the main
// actor and drawn once per chunk, a fast model's answer was shown seconds after
// the server had finished it. The client has no test target of its own, so the
// rule lives in one file that imports no UI (client/DessauChat/
// ReplyStream.swift) and is checked by a Swift main that `swiftc` compiles with
// it. These two tests are how that check reaches CI: one runs it, the other
// holds the server backend to using it.

// TestChatClientReplyStream runs client/tests/reply-stream.sh, which compiles
// the stream with its main and runs it. Without Xcode's Swift toolchain there
// is nothing to compile with, and the test says it skipped rather than passing
// on an empty run.
func TestChatClientReplyStream(t *testing.T) {
	root := repoRootDir(t)
	if _, err := exec.LookPath("xcrun"); err != nil {
		t.Skip("SKIPPED, NOT PASSED: xcrun is not on PATH, so the client's reply stream was not compiled or run")
	}
	if out, err := exec.Command("xcrun", "--find", "swiftc").CombinedOutput(); err != nil {
		t.Skipf("SKIPPED, NOT PASSED: no Swift toolchain (xcrun --find swiftc: %v: %s), "+
			"so the client's reply stream was not compiled or run", err, strings.TrimSpace(string(out)))
	}
	script := filepath.Join(root, "client", "tests", "reply-stream.sh")
	out, err := exec.Command("bash", script).CombinedOutput()
	t.Logf("client/tests/reply-stream.sh:\n%s", out)
	if err != nil {
		t.Fatalf("the client's reply stream is broken (%v); see the output above", err)
	}
}

// TestChatClientReadsRepliesThroughTheReplyStream holds the server backend to
// the one reader: a loop over the bytes written back into the backend runs on
// the main actor, which is the fault.
func TestChatClientReadsRepliesThroughTheReplyStream(t *testing.T) {
	sources := clientSources(t, repoRootDir(t))
	stream, ok := sources["ReplyStream.swift"]
	if !ok {
		t.Fatal("client/DessauChat/ReplyStream.swift is missing; the reply stream has no home of its own")
	}
	for _, forbidden := range []string{"SwiftUI", "AppKit", "UIKit", "AppModel"} {
		if strings.Contains(stream, forbidden) {
			t.Errorf("client/DessauChat/ReplyStream.swift mentions %q; it must compile on its own, "+
				"which is what lets client/tests/reply-stream.sh check it", forbidden)
		}
	}
	backends := sources["Backends.swift"]
	if !strings.Contains(backends, "deliverReply(") {
		t.Error("client/DessauChat/Backends.swift does not read the server's reply through deliverReply()")
	}
	if strings.Contains(backends, "in bytes") {
		t.Error("client/DessauChat/Backends.swift reads the response's bytes itself; on the main actor that makes the window late")
	}
}
