package dis

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestParseManifestRejectsOptionalEnvThatIsNotBare(t *testing.T) {
	for _, name := range []string{"pkg:VAR", "DMN_*"} {
		path := filepath.Join(t.TempDir(), "install.sh")
		script := "### -- Manifest\n### provides: t/x\n### distro: [all]\n### optional_env: [" + name + "]\n### -- End\n"
		if err := os.WriteFile(path, []byte(script), 0o644); err != nil {
			t.Fatal(err)
		}
		_, _, err := parseManifest(path, filepath.Dir(path), "")
		if err == nil || !strings.Contains(err.Error(), "optional_env takes bare parameter names") {
			t.Errorf("%s: err = %v, want the bare names error", name, err)
		}
	}
}

func TestEnvForInstallerOptionalEnv(t *testing.T) {
	ic := &InstallContext{
		parameters: map[string]string{"GLOBAL": "g", "BOTH": "global"},
		scopedParameters: map[string]map[string]string{
			"t/opt": {"BOTH": "scoped", "SCOPED": "s"},
		},
	}
	m := Manifest{Provides: "t/opt", OptionalEnv: []string{"GLOBAL", "BOTH", "SCOPED", "UNSET"}}

	env, err := ic.envForInstaller(m)
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]string{"GLOBAL": "g", "BOTH": "scoped", "SCOPED": "s"}
	if len(env) != len(want) {
		t.Errorf("env = %v, want %v", env, want)
	}
	for k, v := range want {
		if env[k] != v {
			t.Errorf("env[%s] = %q, want %q", k, env[k], v)
		}
	}
	if _, ok := env["UNSET"]; ok {
		t.Error("UNSET is injected, want it left out")
	}

	// Another package's scoped value doesn't leak in
	other := Manifest{Provides: "t/other", OptionalEnv: []string{"SCOPED"}}
	if env, _ := ic.envForInstaller(other); env["SCOPED"] != "" {
		t.Errorf("t/other got SCOPED = %q", env["SCOPED"])
	}
}

func TestEnvForInstallerOptionalEnvRejectsSecrets(t *testing.T) {
	ic := secretsContext(map[string]string{"TOKEN": "test/token"})
	m := Manifest{Provides: "t/opt", OptionalEnv: []string{"TOKEN"}}
	if _, err := ic.envForInstaller(m); err == nil || !strings.Contains(err.Error(), "secrets go in requires_env") {
		t.Errorf("err = %v, want the secrets error", err)
	}
}
