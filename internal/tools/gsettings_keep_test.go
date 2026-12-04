package tools

import (
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

const ddtermSchemaXML = `<?xml version="1.0" encoding="UTF-8"?>
<schemalist>
  <schema id="com.github.amezin.ddterm" path="/com/github/amezin/ddterm/">
    <key name="background-opacity" type="d"><default>0.95</default></key>
  </schema>
  <schema id="com.example.relocatable">
    <key name="x" type="b"><default>true</default></key>
  </schema>
</schemalist>`

// schemaEnv puts a schema file in a fresh schema dir, and points GLib's data
// dirs at empty ones, so the host's schemas don't count.
func schemaEnv(t *testing.T) string {
	t.Helper()
	t.Setenv("XDG_DATA_HOME", t.TempDir())
	t.Setenv("XDG_DATA_DIRS", t.TempDir())
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "ddterm.gschema.xml"), []byte(ddtermSchemaXML), 0o644); err != nil {
		t.Fatal(err)
	}
	return dir
}

// fakeCommands stands in for dconf and gsettings: dconf read answers from
// values, and every call is recorded.
func fakeCommands(t *testing.T, values map[string]string) *[][]string {
	t.Helper()
	var calls [][]string
	old := runCommand
	runCommand = func(name string, args ...string) (string, error) {
		calls = append(calls, append([]string{name}, args...))
		if name == "dconf" && args[0] == "read" {
			return values[args[1]], nil
		}
		return "", nil
	}
	t.Cleanup(func() { runCommand = old })
	return &calls
}

func TestSchemaPath(t *testing.T) {
	dir := schemaEnv(t)
	path, err := SchemaPath(dir, "com.github.amezin.ddterm")
	if err != nil || path != "/com/github/amezin/ddterm/" {
		t.Errorf("SchemaPath = %q, %v", path, err)
	}

	// Found through XDG_DATA_DIRS too
	data := t.TempDir()
	if err := os.MkdirAll(filepath.Join(data, "glib-2.0", "schemas"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Rename(filepath.Join(dir, "ddterm.gschema.xml"), filepath.Join(data, "glib-2.0", "schemas", "ddterm.gschema.xml")); err != nil {
		t.Fatal(err)
	}
	t.Setenv("XDG_DATA_DIRS", data)
	if path, err := SchemaPath("", "com.github.amezin.ddterm"); err != nil || path != "/com/github/amezin/ddterm/" {
		t.Errorf("SchemaPath from XDG_DATA_DIRS = %q, %v", path, err)
	}

	if _, err := SchemaPath("", "com.example.missing"); err == nil || !strings.Contains(err.Error(), "schema com.example.missing not found") {
		t.Errorf("missing schema: err = %v", err)
	}
	if _, err := SchemaPath("", "com.example.relocatable"); err == nil || !strings.Contains(err.Error(), "relocatable") {
		t.Errorf("relocatable schema: err = %v", err)
	}
}

func TestGSettingsKeepLeavesASetKey(t *testing.T) {
	dir := schemaEnv(t)
	calls := fakeCommands(t, map[string]string{"/com/github/amezin/ddterm/background-opacity": "0.8\n"})

	set, err := GSettingsKeep(dir, "com.github.amezin.ddterm", "background-opacity", "0.9")
	if err != nil || set {
		t.Fatalf("GSettingsKeep = %v, %v; want false, nil", set, err)
	}
	want := [][]string{{"dconf", "read", "/com/github/amezin/ddterm/background-opacity"}}
	if !reflect.DeepEqual(*calls, want) {
		t.Errorf("calls = %v, want %v", *calls, want)
	}
}

func TestGSettingsKeepSetsAnUnsetKey(t *testing.T) {
	dir := schemaEnv(t)
	calls := fakeCommands(t, nil)

	set, err := GSettingsKeep(dir, "com.github.amezin.ddterm", "background-opacity", "0.9")
	if err != nil || !set {
		t.Fatalf("GSettingsKeep = %v, %v; want true, nil", set, err)
	}
	want := [][]string{
		{"dconf", "read", "/com/github/amezin/ddterm/background-opacity"},
		{"gsettings", "--schemadir", dir, "set", "com.github.amezin.ddterm", "background-opacity", "0.9"},
	}
	if !reflect.DeepEqual(*calls, want) {
		t.Errorf("calls = %v, want %v", *calls, want)
	}
}
