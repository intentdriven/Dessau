package archtest_test

import (
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// Each person's commit identity is recorded on their own machine, under
// ~/.abcd.noindex: identity/<root commit>.json for one repository, else
// identity.json for every other. Nothing in the repository names who may commit
// to it. A record with nothing enforcing it is a record, not a gate, and
// continuous integration is the wrong place for the question: by the time CI can
// see a divergent author, the fix is a history rewrite. The check belongs at
// commit time, in the committed hook.
//
// These tests execute .githooks/pre-commit against throwaway repositories and a
// throwaway HOME, so they hold the gate to what it DOES rather than to text in
// the file. Each behavior is load-bearing:
//
//   - a matching record passes;
//   - a divergent author or committer blocks, and the refusal names the record
//     so the reader knows which file to look at;
//   - the repository's own record wins over the machine-wide one;
//   - a record that is present but unreadable, or reached through a symlink,
//     blocks (fail closed): an unverifiable identity is never treated as a
//     verified one;
//   - no record passes, and SAYS the identity was not checked;
//   - a file the repository commits is never read as the record.
//
// The gate must also run BEFORE the private name guard, which is permitted to be
// inactive (it warns and continues when no banlist is present). The divergent
// cases pin the ordering by construction: these repositories have no banlist, so
// a gate that ran second would still have to block.

const machineRecord = ".abcd.noindex/identity.json"

// identityFixture is a throwaway repository and the HOME its hook runs under.
type identityFixture struct {
	repo, home string
}

// newIdentityFixture makes a repository with one commit, whose local git
// identity is name/email.
func newIdentityFixture(t *testing.T, name, email string) identityFixture {
	t.Helper()
	f := identityFixture{repo: t.TempDir(), home: t.TempDir()}
	f.git(t, "init", "--quiet")
	f.git(t, "config", "user.name", name)
	f.git(t, "config", "user.email", email)
	f.git(t, "commit", "--quiet", "--allow-empty", "-m", "root")
	return f
}

// env is a deliberately minimal environment. HOME and the git config overrides
// point away from the developer's own settings, so the fixture's identity and
// record are the only ones in play.
func (f identityFixture) env(extra ...string) []string {
	return append([]string{
		"PATH=" + os.Getenv("PATH"),
		"HOME=" + f.home,
		"GIT_CONFIG_GLOBAL=/dev/null",
		"GIT_CONFIG_SYSTEM=/dev/null",
	}, extra...)
}

func (f identityFixture) git(t *testing.T, args ...string) string {
	t.Helper()
	cmd := exec.Command("git", args...)
	cmd.Dir = f.repo
	cmd.Env = f.env()
	out, err := cmd.CombinedOutput()
	if err != nil {
		t.Fatalf("git %s: %v\n%s", strings.Join(args, " "), err, out)
	}
	return strings.TrimSpace(string(out))
}

// record writes content at rel under the fixture's HOME.
func (f identityFixture) record(t *testing.T, rel, content string) string {
	t.Helper()
	path := filepath.Join(f.home, filepath.FromSlash(rel))
	if err := os.MkdirAll(filepath.Dir(path), 0o700); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(content), 0o600); err != nil {
		t.Fatal(err)
	}
	return path
}

func (f identityFixture) repoRecord(t *testing.T) string {
	t.Helper()
	return ".abcd.noindex/identity/" + f.git(t, "rev-list", "--max-parents=0", "HEAD") + ".json"
}

// runPreCommit runs this repository's real pre-commit hook inside the fixture
// and returns its exit status and everything it wrote.
func (f identityFixture) runPreCommit(t *testing.T, extraEnv ...string) (int, string) {
	t.Helper()
	hook := filepath.Join(repoRootDir(t), ".githooks", "pre-commit")
	cmd := exec.Command(hook)
	cmd.Dir = f.repo
	cmd.Env = f.env(extraEnv...)
	out, err := cmd.CombinedOutput()
	var exit *exec.ExitError
	if err != nil && !errors.As(err, &exit) {
		t.Fatalf("running %s: %v\n%s", hook, err, out)
	}
	return cmd.ProcessState.ExitCode(), string(out)
}

const (
	aliceRecord = "{\n  \"name\": \"Alice\",\n  \"email\": \"alice@example.invalid\"\n}\n"
	bobRecord   = "{\n  \"name\": \"Bob\",\n  \"email\": \"bob@example.invalid\"\n}\n"
)

func mustPass(t *testing.T, code int, out string) {
	t.Helper()
	if code != 0 {
		t.Fatalf("pre-commit refused the commit (exit %d):\n%s", code, out)
	}
}

func mustBlockNaming(t *testing.T, code int, out string, names ...string) {
	t.Helper()
	if code == 0 {
		t.Fatalf("pre-commit allowed the commit:\n%s", out)
	}
	for _, name := range names {
		if !strings.Contains(out, name) {
			t.Errorf("the refusal does not name %q:\n%s", name, out)
		}
	}
}

func TestIdentityGatePassesWhenTheIdentityMatchesTheRecord(t *testing.T) {
	f := newIdentityFixture(t, "Alice", "alice@example.invalid")
	f.record(t, machineRecord, aliceRecord)
	code, out := f.runPreCommit(t)
	mustPass(t, code, out)
	if strings.Contains(out, "identity was not checked") {
		t.Errorf("the hook says it did not check an identity it has a record for:\n%s", out)
	}
}

func TestIdentityGateBlocksADivergentIdentityAndNamesTheRecord(t *testing.T) {
	// Both halves are held: the address is what the forge attributes a commit to.
	for _, tc := range []struct{ name, email string }{
		{"Alice", "bob@example.invalid"},
		{"Bob", "alice@example.invalid"},
	} {
		f := newIdentityFixture(t, tc.name, tc.email)
		f.record(t, machineRecord, aliceRecord)
		code, out := f.runPreCommit(t)
		mustBlockNaming(t, code, out, machineRecord, "alice@example.invalid")
	}
}

func TestIdentityGateHoldsTheAuthorAndTheCommitter(t *testing.T) {
	// The environment outranks git's configuration, so a gate reading only
	// user.name and user.email would pass both of these.
	for _, role := range []string{"AUTHOR", "COMMITTER"} {
		f := newIdentityFixture(t, "Alice", "alice@example.invalid")
		f.record(t, machineRecord, aliceRecord)
		code, out := f.runPreCommit(t, "GIT_"+role+"_NAME=Bob", "GIT_"+role+"_EMAIL=bob@example.invalid")
		mustBlockNaming(t, code, out, strings.ToLower(role), "bob@example.invalid")
	}
}

func TestIdentityGatePrefersTheRepositorysOwnRecord(t *testing.T) {
	f := newIdentityFixture(t, "Bob", "bob@example.invalid")
	f.record(t, machineRecord, aliceRecord)
	f.record(t, f.repoRecord(t), bobRecord)
	code, out := f.runPreCommit(t)
	mustPass(t, code, out)

	f = newIdentityFixture(t, "Alice", "alice@example.invalid")
	f.record(t, machineRecord, aliceRecord)
	rel := f.repoRecord(t)
	f.record(t, rel, bobRecord)
	code, out = f.runPreCommit(t)
	mustBlockNaming(t, code, out, rel, "bob@example.invalid")
}

func TestIdentityGateFailsClosedOnARecordItCannotTrust(t *testing.T) {
	for name, content := range map[string]string{
		"malformed":    `{"Name": "Alice", "Email": "alice@example.invalid"}`,
		"empty values": `{"name": "", "email": ""}`,
	} {
		t.Run(name, func(t *testing.T) {
			f := newIdentityFixture(t, "Alice", "alice@example.invalid")
			f.record(t, machineRecord, content)
			code, out := f.runPreCommit(t)
			mustBlockNaming(t, code, out, machineRecord)
		})
	}

	t.Run("unreadable", func(t *testing.T) {
		if os.Geteuid() == 0 {
			t.Skip("running as root: file modes do not deny reads")
		}
		f := newIdentityFixture(t, "Alice", "alice@example.invalid")
		path := f.record(t, machineRecord, aliceRecord)
		if err := os.Chmod(path, 0o000); err != nil {
			t.Fatal(err)
		}
		code, out := f.runPreCommit(t)
		mustBlockNaming(t, code, out, machineRecord)
	})

	t.Run("symlinked record", func(t *testing.T) {
		f := newIdentityFixture(t, "Alice", "alice@example.invalid")
		target := f.record(t, "elsewhere.json", aliceRecord)
		link := filepath.Join(f.home, filepath.FromSlash(machineRecord))
		if err := os.MkdirAll(filepath.Dir(link), 0o700); err != nil {
			t.Fatal(err)
		}
		if err := os.Symlink(target, link); err != nil {
			t.Fatal(err)
		}
		code, out := f.runPreCommit(t)
		mustBlockNaming(t, code, out, machineRecord)
	})
}

func TestIdentityGateSaysSoWhenThereIsNoRecord(t *testing.T) {
	// No record is a person who has not been asked yet: a contributor on a fresh
	// clone must be able to commit, and must be told nothing was checked.
	f := newIdentityFixture(t, "Carol", "carol@example.invalid")
	code, out := f.runPreCommit(t)
	mustPass(t, code, out)
	if !strings.Contains(out, "identity was not checked") {
		t.Errorf("the hook skipped the identity check without saying so:\n%s", out)
	}
}

func TestIdentityGateIgnoresAnIdentityTheRepositoryCommits(t *testing.T) {
	// One person's identity in a shared file tells every other contributor to
	// commit as them.
	f := newIdentityFixture(t, "Bob", "bob@example.invalid")
	dir := filepath.Join(f.repo, ".abcd", "config")
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "identity.json"), []byte(aliceRecord), 0o600); err != nil {
		t.Fatal(err)
	}
	code, out := f.runPreCommit(t)
	mustPass(t, code, out)
}
