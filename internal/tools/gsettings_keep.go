package tools

import (
	"encoding/xml"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// How gsettings-keep works
//
// Some GNOME settings are written by an installer and by another tool, such as
// a theming tool that sets colors and opacity. Setting them on every dis config
// would undo the other tool, and setting them only on install would leave a
// key added later unset on machines already installed. GSettingsKeep sets a
// key only when nobody has: render-config's keep, for GSettings.
//
// gsettings can't tell "never set" from "set": for a key nobody wrote it prints
// the schema's default. dconf can, it prints nothing for such a key, but it
// needs the key's dconf path, which only the schema knows. So GSettingsKeep
// reads the path from the schema's XML, asks dconf, and writes with gsettings,
// which checks the value's type and range (dconf write takes anything).

// runCommand runs a command and returns its standard output. A variable, so
// tests can stand in for dconf and gsettings.
var runCommand = func(name string, args ...string) (string, error) {
	cmd := exec.Command(name, args...)
	var stderr strings.Builder
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		msg := strings.TrimSpace(stderr.String())
		if msg == "" {
			msg = err.Error()
		}
		return "", fmt.Errorf("%s %s: %s", name, strings.Join(args, " "), msg)
	}
	return string(out), nil
}

// GSettingsKeep sets key of schema to value, in GVariant text as gsettings set
// takes it, unless the key already holds a value someone wrote. It reports
// whether it set the key. schemaDir is gsettings' --schemadir, for a schema
// that isn't installed system-wide; "" for none.
func GSettingsKeep(schemaDir, schema, key, value string) (bool, error) {
	path, err := SchemaPath(schemaDir, schema)
	if err != nil {
		return false, err
	}
	current, err := runCommand("dconf", "read", path+key)
	if err != nil {
		return false, err
	}
	if strings.TrimSpace(current) != "" {
		return false, nil
	}
	args := []string{"set", schema, key, value}
	if schemaDir != "" {
		args = append([]string{"--schemadir", schemaDir}, args...)
	}
	if _, err := runCommand("gsettings", args...); err != nil {
		return false, err
	}
	return true, nil
}

// schemaDirs lists the directories GLib looks for schemas in, after schemaDir
// when given: $XDG_DATA_HOME, then each of $XDG_DATA_DIRS, under glib-2.0/schemas.
func schemaDirs(schemaDir string) []string {
	var dirs []string
	if schemaDir != "" {
		dirs = append(dirs, schemaDir)
	}
	dataHome := os.Getenv("XDG_DATA_HOME")
	if dataHome == "" {
		if home, err := os.UserHomeDir(); err == nil {
			dataHome = filepath.Join(home, ".local", "share")
		}
	}
	if dataHome != "" {
		dirs = append(dirs, filepath.Join(dataHome, "glib-2.0", "schemas"))
	}
	dataDirs := os.Getenv("XDG_DATA_DIRS")
	if dataDirs == "" {
		dataDirs = "/usr/local/share:/usr/share"
	}
	for _, d := range filepath.SplitList(dataDirs) {
		if d != "" {
			dirs = append(dirs, filepath.Join(d, "glib-2.0", "schemas"))
		}
	}
	return dirs
}

// SchemaPath returns the dconf path of schema, ending in "/", from its
// .gschema.xml in schemaDir or GLib's schema directories (see schemaDirs).
func SchemaPath(schemaDir, schema string) (string, error) {
	dirs := schemaDirs(schemaDir)
	for _, dir := range dirs {
		files, _ := filepath.Glob(filepath.Join(dir, "*.gschema.xml"))
		for _, file := range files {
			path, found, err := schemaPathIn(file, schema)
			if err != nil {
				return "", err
			}
			if !found {
				continue
			}
			if path == "" {
				return "", fmt.Errorf("schema %s has no path (it is relocatable): gsettings-keep can't find its keys in dconf", schema)
			}
			return path, nil
		}
	}
	return "", fmt.Errorf("schema %s not found in %s", schema, strings.Join(dirs, ", "))
}

// schemaPathIn reads one .gschema.xml and returns the path of schema, and
// whether the file declares schema at all.
func schemaPathIn(file, schema string) (string, bool, error) {
	data, err := os.ReadFile(file)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return "", false, nil
		}
		return "", false, err
	}
	var list struct {
		Schemas []struct {
			ID   string `xml:"id,attr"`
			Path string `xml:"path,attr"`
		} `xml:"schema"`
	}
	if err := xml.Unmarshal(data, &list); err != nil {
		// A broken file of another schema shouldn't stop this one
		return "", false, nil
	}
	for _, s := range list.Schemas {
		if s.ID == schema {
			return s.Path, true, nil
		}
	}
	return "", false, nil
}
