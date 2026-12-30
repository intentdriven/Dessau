package config

import (
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strconv"
	"strings"
	"testing"
)

func TestNewPathsDerivesLayoutFromRoot(t *testing.T) {
	p := NewPaths("/root")

	if got, want := p.UV(), "/root/bin/uv"; got != want {
		t.Errorf("UV() = %q, want %q", got, want)
	}
	if got, want := p.VenvPython(), "/root/venv/bin/python"; got != want {
		t.Errorf("VenvPython() = %q, want %q", got, want)
	}
	// HF_HUB_CACHE must be a real directory or mlx_lm.server's request handler
	// raises CacheNotFound and returns an empty 200.
	if got, want := p.HFCache, "/root/hf/hub"; got != want {
		t.Errorf("HFCache = %q, want %q", got, want)
	}
}

func TestModelDirMapsRepoIDToNestedPath(t *testing.T) {
	p := NewPaths("/root")
	got := p.ModelDir("mlx-community/Qwen3-8B-4bit")
	want := "/root/models/mlx-community/Qwen3-8B-4bit"
	if got != want {
		t.Errorf("ModelDir = %q, want %q", got, want)
	}
}

func TestEnsureDirsCreatesLayout(t *testing.T) {
	p := NewPaths(t.TempDir())
	if err := p.EnsureDirs(); err != nil {
		t.Fatalf("EnsureDirs: %v", err)
	}
	for _, d := range []string{p.Root, p.Bin, p.Models, p.HFCache, p.Logs} {
		if fi, err := os.Stat(d); err != nil || !fi.IsDir() {
			t.Errorf("expected directory %s to exist (err=%v)", d, err)
		}
	}
}

// Dessau serves from one account, so nothing it creates is meant for another
// one: a data root that happens to carry the setgid bit — a DESSAU_ROOT an
// operator pointed at such a directory — is not a reason to make anything in
// it group-writable or sticky. Every layout directory is created 0755 and
// left that way.
func TestEnsureDirsWidensNothingUnderASetgidRoot(t *testing.T) {
	root := t.TempDir()
	if err := os.Chmod(root, 0o775|os.ModeSetgid|os.ModeSticky); err != nil {
		t.Fatal(err)
	}
	p := NewPaths(root)
	if err := p.EnsureDirs(); err != nil {
		t.Fatalf("EnsureDirs: %v", err)
	}
	for _, d := range []string{p.Bin, p.Venv, p.Python, p.Logs, p.Models, filepath.Dir(p.HFCache), p.HFCache} {
		fi, err := os.Stat(d)
		if err != nil {
			t.Fatalf("stat %s: %v", d, err)
		}
		if fi.Mode()&0o022 != 0 || fi.Mode()&os.ModeSticky != 0 {
			t.Errorf("%s mode = %v, want it neither group- nor other-writable nor sticky", d, fi.Mode())
		}
	}
}

// Every path in the layout sits under the root it is derived from, whatever
// that root is: there is no root for which part of the layout moves somewhere
// else. The case that matters is the directory a machine-wide install once
// used, built here from pieces; it is just another root now.
func TestNewPathsKeepsEverythingUnderTheRootItIsGiven(t *testing.T) {
	for _, root := range []string{
		"/root",
		filepath.Join("/Users", "Shared", "Dessau"),
	} {
		p := NewPaths(root)
		for name, got := range map[string]string{
			"Bin": p.Bin, "Venv": p.Venv, "Python": p.Python, "Models": p.Models,
			"HFCache": p.HFCache, "Logs": p.Logs, "Config": p.Config, "State": p.State,
			"Stats": p.Stats, "SelfTest": p.SelfTest,
		} {
			if !strings.HasPrefix(got, root+string(os.PathSeparator)) {
				t.Errorf("NewPaths(%q).%s = %q, want it under the root", root, name, got)
			}
		}
	}
}

// A plain root gets a plain layout: nothing group-writable.
func TestEnsureDirsKeepsTheLayoutPrivate(t *testing.T) {
	p := NewPaths(t.TempDir())
	if err := p.EnsureDirs(); err != nil {
		t.Fatalf("EnsureDirs: %v", err)
	}
	for _, d := range []string{p.Bin, p.Models, p.HFCache, p.Logs} {
		fi, err := os.Stat(d)
		if err != nil {
			t.Fatal(err)
		}
		if fi.Mode()&0o020 != 0 {
			t.Errorf("%s mode = %v, want no group-write", d, fi.Mode())
		}
	}
}

func TestEnsureDirsIsIdempotent(t *testing.T) {
	p := NewPaths(t.TempDir())
	if err := p.EnsureDirs(); err != nil {
		t.Fatalf("first EnsureDirs: %v", err)
	}
	if err := p.EnsureDirs(); err != nil {
		t.Fatalf("second EnsureDirs should be a no-op, got: %v", err)
	}
}

func TestDefaultIsLANExposedAndUnauthenticated(t *testing.T) {
	c := Default()
	if err := c.Validate(); err != nil {
		t.Fatalf("defaults must be valid: %v", err)
	}
	if !c.ExposedToLAN() {
		t.Error("default config should bind the LAN")
	}
	if c.APIKey != "" {
		t.Error("default config should have no API key (auth off)")
	}
}

func TestExposedToLAN(t *testing.T) {
	tests := []struct {
		host string
		want bool
	}{
		{"0.0.0.0", true},
		{"::", true},
		{"", true},
		{"127.0.0.1", false},
		{"localhost", false},
		{"::1", false},
		// A specific interface address is just as reachable from the LAN as
		// the wildcard; the security warnings must not be suppressed by it.
		{"192.0.2.10", true},
		{"198.51.100.5", true},
		{"fe80::1", true},
		{"mac-studio.local", true},
	}
	for _, tt := range tests {
		c := Default()
		c.Host = tt.host
		if got := c.ExposedToLAN(); got != tt.want {
			t.Errorf("host %q: ExposedToLAN = %v, want %v", tt.host, got, tt.want)
		}
	}
}

func TestValidateRejectsBadValues(t *testing.T) {
	tests := []struct {
		name   string
		mutate func(*Config)
	}{
		{"port zero", func(c *Config) { c.Port = 0 }},
		{"port too high", func(c *Config) { c.Port = 70000 }},
		{"empty host", func(c *Config) { c.Host = "" }},
		{"zero concurrency", func(c *Config) { c.DecodeConcurrency = 0 }},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			c := Default()
			tt.mutate(&c)
			if err := c.Validate(); err == nil {
				t.Error("expected validation error, got nil")
			}
		})
	}
}

func TestLoadMissingFileReturnsDefaults(t *testing.T) {
	cfg, _, err := Load(filepath.Join(t.TempDir(), "nope.json"))
	if err != nil {
		t.Fatalf("Load of missing file should succeed: %v", err)
	}
	if cfg.Port != Default().Port {
		t.Errorf("Port = %d, want default %d", cfg.Port, Default().Port)
	}
}

func TestSaveLoadRoundTrip(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	want := Default()
	want.Port = 12345
	want.APIKey = "bh_secret"
	want.IdleTimeoutSec = 600

	if err := Save(path, want); err != nil {
		t.Fatalf("Save: %v", err)
	}
	got, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if !reflect.DeepEqual(got, want) {
		t.Errorf("round trip mismatch:\n got %+v\nwant %+v", got, want)
	}
}

// A config file written by an older build (missing newer keys) must still load,
// with the absent keys taking their default values.
func TestLoadPartialFileKeepsDefaultsForMissingKeys(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(path, []byte(`{"port": 9999}`), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if cfg.Port != 9999 {
		t.Errorf("Port = %d, want 9999", cfg.Port)
	}
	if cfg.Host != Default().Host {
		t.Errorf("Host = %q, want default %q", cfg.Host, Default().Host)
	}
	if cfg.DecodeConcurrency != Default().DecodeConcurrency {
		t.Errorf("DecodeConcurrency = %d, want default %d",
			cfg.DecodeConcurrency, Default().DecodeConcurrency)
	}
}

func TestSaveRejectsInvalidConfig(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	c := Default()
	c.Port = -1
	if err := Save(path, c); err == nil {
		t.Fatal("expected Save to reject invalid config")
	}
	if _, err := os.Stat(path); err == nil {
		t.Error("invalid config must not be written to disk")
	}
}

func TestLoadCorruptFileReturnsError(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(path, []byte("{not json"), 0o600); err != nil {
		t.Fatal(err)
	}
	if _, _, err := Load(path); err == nil {
		t.Fatal("expected error for corrupt config")
	}
}

func TestDefaultRootHonorsEnvOverride(t *testing.T) {
	dir := t.TempDir()
	t.Setenv("DESSAU_ROOT", dir)

	got, err := DefaultRoot()
	if err != nil {
		t.Fatal(err)
	}
	if got != dir {
		t.Errorf("DefaultRoot() = %q, want the DESSAU_ROOT override %q", got, dir)
	}
}

// With no DESSAU_ROOT the root is this account's own Application Support
// directory, whatever else exists on the Mac.
func TestDefaultRootIsThisAccountsOwnDirectory(t *testing.T) {
	t.Setenv("DESSAU_ROOT", "")
	home := t.TempDir()
	t.Setenv("HOME", home)

	got, err := DefaultRoot()
	if err != nil {
		t.Fatal(err)
	}
	if want := filepath.Join(home, "Library", "Application Support", "Dessau"); got != want {
		t.Errorf("DefaultRoot() = %q, want %q", got, want)
	}
}

// The three ways the code asks where this account's data lives agree, and
// every one of them answers with the account's own Application Support
// directory: there is no machine-wide root for any of them to pick instead.
// This is the behaviour archtest's TestNoMachineWideDataRoot guards by
// spelling; this test is what holds it when the spelling changes.
func TestEveryRootIsThisAccountsOwnDirectory(t *testing.T) {
	t.Setenv("DESSAU_ROOT", "") // restored afterwards; unset for the test
	if err := os.Unsetenv("DESSAU_ROOT"); err != nil {
		t.Fatal(err)
	}
	home := t.TempDir()
	t.Setenv("HOME", home)
	want := filepath.Join(home, "Library", "Application Support", "Dessau")

	for name, root := range map[string]func() (string, error){
		"DefaultRoot":   DefaultRoot,
		"InstalledRoot": InstalledRoot,
		"AccountHome":   AccountHome,
	} {
		got, err := root()
		if err != nil {
			t.Errorf("%s: %v", name, err)
			continue
		}
		if got != want {
			t.Errorf("%s() = %q, want %q", name, got, want)
		}
	}
}

// A layout directory the operator pointed elsewhere (models on an external
// disk) keeps working.
func TestEnsureDirsFollowsSymlinkedLayoutDir(t *testing.T) {
	root := t.TempDir()
	external := t.TempDir()
	if err := os.Symlink(external, filepath.Join(root, "models")); err != nil {
		t.Fatal(err)
	}
	if err := NewPaths(root).EnsureDirs(); err != nil {
		t.Fatalf("EnsureDirs refused a symlinked models directory: %v", err)
	}
}

// Per-model settings survive a save and a load, so a switch the operator set in
// Settings still applies after a restart.
// One structure holds every per-model setting, so one round trip is what
// proves the file carries all of them — merging, pinning and a sampling
// override together on one model, and each of them alone on another.
func TestSaveLoadRoundTripKeepsPerModelSettings(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	want := Default()
	want.Models = map[string]ModelSettings{
		"mlx-community/Qwen3-8B-4bit": {
			MergeSystemMessages: true,
			Pinned:              true,
			Sampling:            Sampling{Temperature: f64(0.2), MaxTokens: intp(4096)},
		},
		"org/merger":  {MergeSystemMessages: true},
		"org/pinned":  {Pinned: true},
		"org/sampled": {Sampling: Sampling{TopK: intp(40)}},
	}

	if err := Save(path, want); err != nil {
		t.Fatalf("Save: %v", err)
	}
	got, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if !reflect.DeepEqual(got, want) {
		t.Errorf("round trip mismatch:\n got %+v\nwant %+v", got, want)
	}
	if !reflect.DeepEqual(got.PinnedIDs(), []string{"mlx-community/Qwen3-8B-4bit", "org/pinned"}) {
		t.Errorf("PinnedIDs = %v, want the two pinned models in a stable order", got.PinnedIDs())
	}
}

// A per-model entry is settings for one model, so a file written by a newer
// build — one carrying a setting this build does not know — still loads, with
// the settings this build does know intact.
func TestLoadPerModelIgnoresUnknownSettings(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,` +
		`"models":{"mlx-community/Qwen3-8B-4bit":{"merge_system_messages":true,"seed":7}}}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if !cfg.Models["mlx-community/Qwen3-8B-4bit"].MergeSystemMessages {
		t.Error("merge_system_messages was lost next to a setting this build does not know")
	}
}

// The keys of the per-model map name models. A key that is not a well-formed
// repo id names nothing and is refused, so the map cannot fill up with
// entries no request can ever match.
func TestValidateModelKeys(t *testing.T) {
	cases := []struct {
		name    string
		key     string
		wantErr bool
	}{
		{"a repo id", "mlx-community/Qwen3-8B-4bit", false},
		{"no organization", "Qwen3-8B-4bit", true},
		{"a path traversal", "../../etc", true},
		{"an empty key", "", true},
		{"a trailing segment", "mlx-community/Qwen3/extra", true},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			err := ValidateModelKeys(map[string]ModelSettings{c.key: {MergeSystemMessages: true}})
			if (err != nil) != c.wantErr {
				t.Errorf("ValidateModelKeys(%q) error = %v, want error: %v", c.key, err, c.wantErr)
			}
		})
	}
}

// A settings file carrying a per-model key that names no model must still
// load: the panel serves the stored settings into its form and the form posts
// them back, so a key that is refused rather than dropped would come back on
// the next save and refuse it — wedging every settings change there is. It is
// dropped and reported, the way an unusable sampling override beside it is.
func TestLoadDropsAPerModelKeyThatNamesNoModel(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"models":{` +
		`"../../etc":{"merge_system_messages":true},` +
		`"mlx-community/Qwen3-8B-4bit":{"merge_system_messages":true}}}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if _, bad := cfg.Models["../../etc"]; bad {
		t.Errorf("a key that names no model survived the load: %+v", cfg.Models)
	}
	if !cfg.Models["mlx-community/Qwen3-8B-4bit"].MergeSystemMessages {
		t.Errorf("the usable setting beside it was dropped too: %+v", cfg.Models)
	}
	if len(notices.All()) != 1 || !strings.Contains(notices.All()[0], "../../etc") {
		t.Errorf("dropped = %v, want the one unusable key named", notices.All())
	}
	// The whole point: what loaded is a config that can be saved again.
	if err := cfg.Validate(); err != nil {
		t.Errorf("the loaded config does not validate: %v", err)
	}
	if err := ValidateModelKeys(cfg.Models); err != nil {
		t.Errorf("the loaded config would be refused by the next settings save: %v", err)
	}
}

// The per-model settings a build before this one wrote are not read. They lived
// in three places — a sampling override map, a per-model settings map and a
// pinned list — and unifying them is a change to the settings file rather than
// a tidy-up, so pre-1.0 the operator makes it and no migration code carries it
// (iss-2609062213413447).
//
// What must not happen is silence. A model that was pinned is not pinned any
// more, and an operator who is not told will find that out when a request is
// refused. Every superseded key is named as ignored, once, at the start that
// ignored it — and nothing else in the file is touched.
func TestLoadReportsTheSupersededPerModelKeysAndKeepsEverythingElse(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,` +
		`"api_key":"bh_kept","preload":["org/warm"],"statistics":true,` +
		`"model_sampling":{"org/a":{"temperature":0.2}},` +
		`"per_model":{"org/a":{"merge_system_messages":true}},` +
		`"pinned":["org/a"]}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	for _, key := range []string{"model_sampling", "per_model", "pinned"} {
		if !slices.ContainsFunc(notices.Ignored, func(s string) bool { return strings.HasPrefix(s, key+" ") }) {
			t.Errorf("ignored = %v, want %q named as no longer read", notices.Ignored, key)
		}
	}
	if len(notices.Ignored) != 3 {
		t.Errorf("ignored = %v, want exactly the three superseded keys", notices.Ignored)
	}
	if len(cfg.Models) != 0 {
		t.Errorf("Models = %+v, want nothing carried over from the old keys", cfg.Models)
	}
	// Everything else in the file is untouched: a settings file is not thrown
	// away because part of it is out of date.
	if cfg.APIKey != "bh_kept" || cfg.Port != 11535 || cfg.Host != "0.0.0.0" ||
		!cfg.Statistics || !reflect.DeepEqual(cfg.Preload, []string{"org/warm"}) {
		t.Errorf("the rest of the file did not survive the superseded keys: %+v", cfg)
	}
	// And what loaded saves again, in the new shape, with the old keys gone.
	if err := Save(path, cfg); err != nil {
		t.Fatalf("Save: %v", err)
	}
	written, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	for _, key := range []string{"model_sampling", "per_model", "\"pinned\""} {
		if strings.Contains(string(written), key) {
			t.Errorf("the next save wrote %s again: %s", key, written)
		}
	}
}

// An entry with nothing on it is not settings for a model, it is a name in a
// map. It is dropped rather than kept — an empty object holds a slot against
// the ceiling and comes back on the next save — and dropped silently, because
// nothing was ignored: nothing was asked for.
func TestLoadDropsAModelEntryWithNoSettingsOnIt(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"models":{` +
		`"org/empty":{},"org/pinned":{"pinned":true}}}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if _, kept := cfg.Models["org/empty"]; kept {
		t.Errorf("an entry with no settings on it was kept: %+v", cfg.Models)
	}
	if !cfg.Models["org/pinned"].Pinned {
		t.Errorf("the entry beside it was dropped too: %+v", cfg.Models)
	}
	if len(notices.All()) != 0 {
		t.Errorf("notices = %v, want nothing said about an entry that asked for nothing", notices.All())
	}
}

// Two spellings of one model id would make the effective settings depend on
// map iteration order, so the later one in sorted order is dropped.
func TestLoadDropsADuplicatePerModelSpelling(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"models":{` +
		`"MLX-Community/Qwen3-8B-4bit":{"merge_system_messages":true},` +
		`"mlx-community/Qwen3-8B-4bit":{}}}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(cfg.Models) != 1 {
		t.Errorf("per-model settings = %+v, want one of the two spellings", cfg.Models)
	}
	if len(notices.All()) != 1 || !strings.Contains(notices.All()[0], "duplicate") {
		t.Errorf("dropped = %v, want the duplicate spelling named", notices.All())
	}
}

// Statistics is off in a fresh install and stays off through a save-and-load
// round trip that never names it: adr-2609061503319212 makes local recording a
// strict opt-in, so a configuration file written by a build that predates the
// switch must come back with it off rather than absent-meaning-on.
func TestStatisticsIsOffByDefaultAndSurvivesARoundTrip(t *testing.T) {
	if Default().Statistics {
		t.Error("a fresh install records request statistics; it must be off until the operator turns it on")
	}

	path := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(path, []byte(`{"host":"127.0.0.1","port":11535,"decode_concurrency":1}`), 0o600); err != nil {
		t.Fatal(err)
	}
	loaded, _, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if loaded.Statistics {
		t.Error("a configuration file that does not name the switch loaded with statistics on")
	}

	loaded.Statistics = true
	if err := Save(path, loaded); err != nil {
		t.Fatal(err)
	}
	again, _, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if !again.Statistics {
		t.Error("the switch did not survive being saved and read back")
	}
}

// The pinned list is what protects a model from eviction, so it has to survive
// a round trip through the settings file exactly as it was saved.
func TestSaveLoadRoundTripKeepsPinnedModels(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	c := Default()
	c.Models = map[string]ModelSettings{
		"mlx-community/Qwen3-8B-4bit": {Pinned: true},
		"org/reviewer":                {Pinned: true},
	}

	if err := Save(path, c); err != nil {
		t.Fatalf("Save: %v", err)
	}
	got, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(notices.All()) != 0 {
		t.Errorf("dropped = %v, want nothing dropped", notices.All())
	}
	want := []string{"mlx-community/Qwen3-8B-4bit", "org/reviewer"}
	if !reflect.DeepEqual(got.PinnedIDs(), want) {
		t.Errorf("PinnedIDs = %v, want %v", got.PinnedIDs(), want)
	}
}

// A pin is matched against the id a request resolves to, so an entry of any
// other shape names nothing and would sit in the settings file looking
// effective while protecting no model. Refusing it at the point of saving is
// the only moment the operator is there to see it.
func TestValidateRefusesPinsThatNameNoModel(t *testing.T) {
	cases := []struct {
		name   string
		pinned []string
		want   string
	}{
		{"not a repo id", []string{"../../etc"}, "not a model id"},
		{"two spellings of one model", []string{"Org/M", "org/m"}, "name the same model"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			c := Default()
			c.Models = map[string]ModelSettings{}
			for _, id := range tc.pinned {
				c.Models[id] = ModelSettings{Pinned: true}
			}
			err := c.Validate()
			if err == nil {
				t.Fatalf("Validate accepted pinned %v", tc.pinned)
			}
			if !strings.Contains(err.Error(), tc.want) {
				t.Errorf("Validate error = %q, want it to mention %q", err, tc.want)
			}
		})
	}
}

// Everything saved lands in config.json, which Load refuses above
// MaxConfigBytes — and a config.json that cannot be read sends the next start
// into its fail-closed loopback-only branch. A bounded list keeps this field
// from being the lever for that.
func TestValidateRefusesMorePinsThanTheCeiling(t *testing.T) {
	c := Default()
	c.Models = map[string]ModelSettings{}
	for i := 0; i <= MaxModels; i++ {
		c.Models[fmt.Sprintf("org/m%d", i)] = ModelSettings{Pinned: true}
	}
	err := c.Validate()
	if err == nil {
		t.Fatalf("Validate accepted %d pins, over the %d ceiling", len(c.Models), MaxModels)
	}
	if !strings.Contains(err.Error(), strconv.Itoa(MaxModels)) {
		t.Errorf("Validate error = %q, want it to give the ceiling", err)
	}
}

// The file path, not the settings path: a hand-edited pin that names nothing
// is dropped and reported rather than refusing the whole file, which would
// send the next start into its fail-closed loopback-only mode over one entry.
func TestLoadDropsAPinThatNamesNoModel(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"models":{` +
		`"../../etc":{"pinned":true},"org/keeper":{"pinned":true},"ORG/keeper":{"pinned":true}}}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if !reflect.DeepEqual(cfg.PinnedIDs(), []string{"ORG/keeper"}) {
		t.Errorf("PinnedIDs = %v, want only the first usable spelling", cfg.PinnedIDs())
	}
	if len(notices.All()) != 2 {
		t.Fatalf("dropped = %v, want the bad id and the duplicate spelling named", notices.All())
	}
	if !strings.Contains(notices.All()[0], "../../etc") {
		t.Errorf("dropped = %v, want the entry that names no model named", notices.All())
	}
	if !strings.Contains(notices.All()[1], "duplicate") {
		t.Errorf("dropped = %v, want the duplicate spelling named", notices.All())
	}
	// The whole point: what loaded is a config that can be saved again.
	if err := cfg.Validate(); err != nil {
		t.Errorf("the loaded config does not validate: %v", err)
	}
}

// Clone exists so a posted body cannot reach the live configuration before
// Validate has looked at it. A shared map would defeat that for the per-model
// settings exactly as a shared backing array would for the preload list.
func TestClonePerModelSharesNoStorage(t *testing.T) {
	c := Default()
	c.Models = map[string]ModelSettings{"org/a": {Pinned: true}}
	clone := c.Clone()
	clone.Models["org/a"] = ModelSettings{}
	clone.Models["org/b"] = ModelSettings{Pinned: true}
	if !c.Models["org/a"].Pinned || len(c.Models) != 1 {
		t.Errorf("the clone wrote through to the original: %v", c.Models)
	}
}

// The two bounds together, for the pinned list as for the override map beside
// it: a full list, at the longest ids allowed, must still round-trip through
// the file rather than write one the next start cannot read.
func TestAFullPinnedListStillFitsTheConfigFile(t *testing.T) {
	c := Default()
	c.Models = map[string]ModelSettings{}
	for i := range MaxModels {
		c.Models[fmt.Sprintf("%s%03d/%s",
			strings.Repeat("o", MaxRepoComponent-3), i, strings.Repeat("n", MaxRepoComponent))] = ModelSettings{Pinned: true}
	}
	if err := c.Validate(); err != nil {
		t.Fatalf("Validate: %v", err)
	}
	path := filepath.Join(t.TempDir(), "config.json")
	if err := Save(path, c); err != nil {
		t.Fatalf("Save: %v — a legal pinned list does not fit the file", err)
	}
	loaded, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(notices.All()) != 0 {
		t.Errorf("dropped %v from a config within every limit", notices.All())
	}
	if len(loaded.PinnedIDs()) != MaxModels {
		t.Errorf("loaded %d pins, want %d", len(loaded.PinnedIDs()), MaxModels)
	}
}

// The budget is typed in gigabytes and stored in bytes: one unit in the file,
// whatever the panel puts in front of the operator.
func TestSaveLoadRoundTripKeepsTheMemoryBudget(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	c := Default()
	c.MaxResidentBytes = 96 << 30
	if err := Save(path, c); err != nil {
		t.Fatalf("Save: %v", err)
	}
	got, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if got.MaxResidentBytes != c.MaxResidentBytes {
		t.Errorf("MaxResidentBytes = %d, want %d", got.MaxResidentBytes, c.MaxResidentBytes)
	}
}

// A fresh install stores no explicit budget: zero means "the default share of
// this Mac's memory", and omitempty keeps the key out of the file, so a config
// written on one Mac does not carry another one's figure.
func TestADefaultConfigStoresNoMemoryBudget(t *testing.T) {
	if got := Default().MaxResidentBytes; got != 0 {
		t.Errorf("Default().MaxResidentBytes = %d, want 0 — the default is resolved, not stored", got)
	}
	path := filepath.Join(t.TempDir(), "config.json")
	if err := Save(path, Default()); err != nil {
		t.Fatalf("Save: %v", err)
	}
	b, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(b), "max_resident_bytes") {
		t.Errorf("a default config wrote a memory budget:\n%s", b)
	}
}

// Validate is the settings path, where a human is waiting for an answer. It
// stays machine-independent — the ceiling is checked where the machine's size
// is known — so the only rule here is the one that holds on every Mac.
func TestValidateRefusesANegativeMemoryBudget(t *testing.T) {
	c := Default()
	c.MaxResidentBytes = -1
	if err := c.Validate(); err == nil {
		t.Fatal("Validate accepted a negative memory budget")
	}
	c.MaxResidentBytes = 64 << 30
	if err := c.Validate(); err != nil {
		t.Errorf("Validate refused a budget larger than this Mac's memory: %v", err)
	}
}

// A hand-edited file with an unusable budget must still load. Refusing it
// sends main into its fail-closed loopback-only branch, so the API key and the
// bind address a user set go unused over one number that can simply fall back
// to the default.
func TestLoadDropsAnUnusableMemoryBudget(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,` +
		`"api_key":"bh_keep","max_resident_bytes":-5}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if cfg.MaxResidentBytes != 0 {
		t.Errorf("MaxResidentBytes = %d, want 0 — an unusable figure falls back to the default",
			cfg.MaxResidentBytes)
	}
	if cfg.APIKey != "bh_keep" {
		t.Errorf("APIKey = %q, want the file's key — one bad figure must not reset the install", cfg.APIKey)
	}
	if len(notices.All()) != 1 || !strings.Contains(notices.All()[0], "max_resident_bytes") {
		t.Errorf("dropped = %v, want the memory budget named", notices.All())
	}
	if err := cfg.Validate(); err != nil {
		t.Errorf("the loaded config does not validate: %v", err)
	}
}

// The settings path, where a human is waiting: a key far longer than anything
// that could be one is refused, and the refusal names the field so the person
// who posted it knows which of a dozen settings was the problem.
func TestValidateRefusesAnOverlongAPIKey(t *testing.T) {
	c := Default()
	c.APIKey = strings.Repeat("k", MaxAPIKeyBytes+1)

	err := c.Validate()
	if err == nil {
		t.Fatalf("Validate accepted an API key of %d bytes", len(c.APIKey))
	}
	if !strings.Contains(err.Error(), "api_key") {
		t.Errorf("Validate error = %q, want it to name the api_key field", err)
	}
	c.APIKey = strings.Repeat("k", MaxAPIKeyBytes)
	if err := c.Validate(); err != nil {
		t.Errorf("Validate refused a key at the ceiling: %v", err)
	}
}

// The same rule on the preload list, and the same reason: everything saved is
// written to config.json, which Load refuses to read above MaxConfigBytes.
func TestValidateRefusesTooLongAPreloadList(t *testing.T) {
	c := Default()
	for i := range MaxPreload + 1 {
		c.Preload = append(c.Preload, fmt.Sprintf("org/model-%d", i))
	}

	err := c.Validate()
	if err == nil {
		t.Fatalf("Validate accepted a preload list of %d models", len(c.Preload))
	}
	if !strings.Contains(err.Error(), "preload") {
		t.Errorf("Validate error = %q, want it to name the preload field", err)
	}
	if !strings.Contains(err.Error(), strconv.Itoa(MaxPreload)) {
		t.Errorf("Validate error = %q, want it to give the ceiling", err)
	}
	c.Preload = c.Preload[:MaxPreload]
	if err := c.Validate(); err != nil {
		t.Errorf("Validate refused a list at the ceiling: %v", err)
	}
}

// The file path, not the settings path. A key too long to be one is trimmed
// and reported rather than refusing the whole file — which would send the next
// start into its fail-closed loopback-only branch — and rather than being
// cleared, which would leave a LAN-exposed server open to everyone on the
// network over a hand-edit.
func TestLoadTrimsAnOverlongAPIKeyRatherThanRefusingTheFile(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	key := strings.Repeat("k", MaxAPIKeyBytes+64)
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"api_key":"` + key + `"}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(cfg.APIKey) != MaxAPIKeyBytes {
		t.Errorf("APIKey is %d bytes, want it trimmed to %d", len(cfg.APIKey), MaxAPIKeyBytes)
	}
	if cfg.APIKey == "" {
		t.Error("the key was cleared, which opens a LAN-exposed server to the network")
	}
	// Repaired, not ignored: the trimmed key is the key clients must send from
	// now on, and an operator told it was ignored has been told the opposite of
	// what happened.
	if len(notices.Repaired) != 1 || !strings.Contains(notices.Repaired[0], "api_key") {
		t.Errorf("repaired = %v, want the api_key named", notices.Repaired)
	}
	if len(notices.Ignored) != 0 {
		t.Errorf("ignored = %v, want the trimmed key reported as in force, not as ignored", notices.Ignored)
	}
	// The whole point: what loaded is a config that can be saved again.
	if err := cfg.Validate(); err != nil {
		t.Errorf("the loaded config does not validate: %v", err)
	}
}

// The trim steps back to the last whole character, and a value that is not
// UTF-8 at all has no whole character to step back to. Load cannot produce one
// today — encoding/json coerces anything invalid to U+FFFD — but the safety of
// clearing a key can rest on nothing but this function: an empty key is an
// open server on a LAN-exposed install, so it is refused here rather than
// somewhere else's invariant.
func TestSanitizeAPIKeyNeverClearsTheKey(t *testing.T) {
	c := Default()
	c.APIKey = strings.Repeat("\xff", MaxAPIKeyBytes+88)

	repaired := c.sanitizeAPIKey()

	if c.APIKey == "" {
		t.Fatal("sanitizing cleared the API key, which opens a LAN-exposed server to the network")
	}
	if len(c.APIKey) > MaxAPIKeyBytes {
		t.Errorf("APIKey is %d bytes, want at most %d", len(c.APIKey), MaxAPIKeyBytes)
	}
	if len(repaired) != 1 {
		t.Errorf("repaired = %v, want the api_key named once", repaired)
	}
}

// The same on the preload list: the entries beyond the ceiling are dropped and
// named, and the file still loads.
func TestLoadTrimsAnOversizePreloadList(t *testing.T) {
	path := filepath.Join(t.TempDir(), "config.json")
	ids := make([]string, 0, MaxPreload+3)
	for i := range MaxPreload + 3 {
		ids = append(ids, fmt.Sprintf(`"org/model-%d"`, i))
	}
	body := `{"port":11535,"host":"0.0.0.0","decode_concurrency":4,"preload":[` +
		strings.Join(ids, ",") + `]}`
	if err := os.WriteFile(path, []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, notices, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(cfg.Preload) != MaxPreload {
		t.Errorf("Preload holds %d models, want it trimmed to %d", len(cfg.Preload), MaxPreload)
	}
	if len(cfg.Preload) > 0 && cfg.Preload[0] != "org/model-0" {
		t.Errorf("Preload starts at %q, want the list trimmed from the end", cfg.Preload[0])
	}
	// Ignored, not repaired: the entries beyond the ceiling are not in force in
	// any form, and setting them again is the only way to get them.
	if len(notices.Ignored) != 1 || !strings.Contains(notices.Ignored[0], "preload") {
		t.Errorf("ignored = %v, want the preload list named", notices.Ignored)
	}
	if err := cfg.Validate(); err != nil {
		t.Errorf("the loaded config does not validate: %v", err)
	}
}

// The default decode concurrency is one batched request, so that a model with
// no served context of its own is served at the largest window the budget
// allows: the derived window shrinks in proportion to the sequences charged,
// and at four a 128 GB Mac serves the long-context models it holds at a
// quarter of what it serves them at one. A saved figure is a figure of the
// operator's and is never rewritten by a change of default.
func TestTheDefaultDecodeConcurrencyIsOneAndASavedFigureIsKept(t *testing.T) {
	if got := Default().DecodeConcurrency; got != 1 {
		t.Errorf("Default().DecodeConcurrency = %d, want 1", got)
	}
	path := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(path, []byte(`{"decode_concurrency": 4}`), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, _, err := Load(path)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if cfg.DecodeConcurrency != 4 {
		t.Errorf("DecodeConcurrency = %d after loading a file that says 4, want 4 kept", cfg.DecodeConcurrency)
	}
}
