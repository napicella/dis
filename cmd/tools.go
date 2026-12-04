package cmd

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"

	"github.com/napicella/dis/internal/rcstate"
	"github.com/napicella/dis/internal/tools"
	"github.com/spf13/cobra"
)

var toolsCmd = &cobra.Command{
	Use:   "tools",
	Short: "Collection of helper tools for use inside installer scripts",
	Args:  unknownSubcommand,
	RunE:  showHelp,
}

// ── GNOME shortcut ────────────────────────────────────────────────────────────

var createGnomeShortCmd = &cobra.Command{
	Use:   "create-gnome-shortcut",
	Short: "Create a GNOME keyboard shortcut.",
	Long: `Create a GNOME keyboard shortcut with the name provided. For example:
dis tools create-gnome-shortcut --name test-key --cmd date --bind "<Super>Insert"

creates a shortcut named "test-key" that runs "date" when pressing the keys Super + Insert.
`,
	RunE: createGnomeShortcutCmdFn,
}

var (
	name    string
	command string
	binding string
)

func init() {
	createGnomeShortCmd.Flags().StringVar(&name, "name", "", "shortcut name")
	createGnomeShortCmd.Flags().StringVar(&command, "cmd", "", "command to run")
	createGnomeShortCmd.Flags().StringVar(&binding, "bind", "", "keybinding (e.g. <Super>q)")

	createGnomeShortCmd.MarkFlagRequired("name")
	createGnomeShortCmd.MarkFlagRequired("cmd")
	createGnomeShortCmd.MarkFlagRequired("bind")

	toolsCmd.AddCommand(createGnomeShortCmd)

	// RC helpers
	rcFlags(addRCInitCmd)
	rcFlags(addRCEnvCmd)
	addRCPathCmd.Flags().StringVar(&rcName, "name", "", "section identifier (unique per file)")
	addRCPathCmd.Flags().StringArrayVar(&rcPaths, "path", nil, "directory to prepend to PATH, skipped if PATH already has it (repeatable, required)")
	addRCPathCmd.MarkFlagRequired("name") //nolint:errcheck
	addRCPathCmd.MarkFlagRequired("path") //nolint:errcheck
	rcFlags(addRCAliasesCmd)
	addRCAliasesCmd.Flags().StringVar(&rcOwner, "owner", "", "lock the section to this owner (package name); only the same owner can overwrite or remove it")
	rcFlags(addHomeRCCmd)
	rmRCSectionCmd.Flags().StringVar(&rcFile, "file", "", "generated file: "+strings.Join(rcstate.Files, ", "))
	rmRCSectionCmd.Flags().StringVar(&rcName, "name", "", "section identifier (unique per file)")
	rmRCSectionCmd.Flags().StringVar(&rcOwner, "owner", "", "owner the section is locked to, if any; a locked section can only be removed by its owner")
	rmRCSectionCmd.MarkFlagRequired("file") //nolint:errcheck
	rmRCSectionCmd.MarkFlagRequired("name") //nolint:errcheck
	toolsCmd.AddCommand(addRCInitCmd)
	toolsCmd.AddCommand(addRCEnvCmd)
	toolsCmd.AddCommand(addRCPathCmd)
	toolsCmd.AddCommand(addRCAliasesCmd)
	toolsCmd.AddCommand(rmRCSectionCmd)
	toolsCmd.AddCommand(addHomeRCCmd)

	exportEnvCmd.Flags().StringVar(&exportKey, "key", "", "key to export")
	exportEnvCmd.Flags().StringVar(&exportValue, "value", "", "value to export")
	toolsCmd.AddCommand(exportEnvCmd)

	toolsCmd.AddCommand(renderConfigCmd)

	gsettingsKeepCmd.Flags().StringVar(&gsettingsSchemaDir, "schemadir", "", "directory of the schema, when it isn't installed system-wide (as gsettings --schemadir)")
	toolsCmd.AddCommand(gsettingsKeepCmd)

	rootCmd.AddCommand(toolsCmd)
}

func createGnomeShortcutCmdFn(cmd *cobra.Command, _ []string) error {
	index, path, err := tools.CreateGNOMEShortcut(name, command, binding)
	if err != nil {
		return err
	}

	fmt.Println("Created shortcut:")
	fmt.Printf("  custom%d\n", index)
	fmt.Printf("  %s -> %s (%s)\n", binding, name, command)
	fmt.Printf("  path: %s\n", path)

	return nil
}

// ── RC helpers ────────────────────────────────────────────────────────────────

var (
	rcName    string
	rcContent string
	rcOwner   string
	rcPaths   []string
	rcFile    string
)

// rcFlags registers --name and --content on a command and marks them required.
func rcFlags(cmd *cobra.Command) {
	cmd.Flags().StringVar(&rcName, "name", "", "section identifier (unique per file)")
	cmd.Flags().StringVar(&rcContent, "content", "", "content to write into the section")
	cmd.MarkFlagRequired("name")    //nolint:errcheck
	cmd.MarkFlagRequired("content") //nolint:errcheck
}

// rcSectionsHelp is shared by the add-rc-* commands.
const rcSectionsHelp = `The generated files are rendered from ~/.local/share/dis/sections.yaml:
don't edit them, the next write overwrites the change (after backing up the
file). An updated section keeps its place in the file.

Run from an installer, the section is owned by the installer's package
($DIS_PACKAGE). The last writer wins: a section is replaced, and changes owner,
unless it is locked to another owner.`

// updateRCState applies fn to the rc state and renders the generated files. A
// section locked to another owner is skipped with a warning, not an error.
func updateRCState(fn func(*rcstate.State) error) error {
	store, err := rcstate.DefaultStore()
	if err != nil {
		return err
	}
	err = store.Update(fn)
	if errors.Is(err, rcstate.ErrLocked) {
		fmt.Fprintf(os.Stderr, "skipping section: %v\n", err)
		return nil
	}
	return err
}

// upsertRCSection writes a section to a generated file, owned by the running
// installer's package, or locked to --owner when it is set.
func upsertRCSection(file, content string) error {
	sec := rcstate.Section{Name: rcName, Owner: os.Getenv("DIS_PACKAGE"), Content: content}
	if rcOwner != "" {
		sec.Owner, sec.Locked = rcOwner, true
	}
	return updateRCState(func(st *rcstate.State) error { return st.Upsert(file, sec) })
}

var addRCInitCmd = &cobra.Command{
	Use:   "add-rc-init",
	Short: "Upsert a named section in ~/rc/configs-generated/bash_init",
	Long: `Upsert a named section in ~/rc/configs-generated/bash_init.

bash_init is intended for code that must run in interactive shells (e.g.
tool activation hooks). It is sourced by ~/.bashrc, not by the dis wrapper.

` + rcSectionsHelp + `

Example:
  dis tools add-rc-init \
    --name "Autojump" \
    --content '[[ -s ~/.autojump/etc/profile.d/autojump.sh ]] && source ~/.autojump/etc/profile.d/autojump.sh'
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		return upsertRCSection("bash_init", rcContent)
	},
}

var addRCEnvCmd = &cobra.Command{
	Use:   "add-rc-env",
	Short: "Upsert a named section in ~/rc/configs-generated/bash_env",
	Long: `Upsert a named section in ~/rc/configs-generated/bash_env.

bash_env is intended for environment variables (exports). It is sourced in
every shell that loads ~/rc/bash_config.sh, interactive or not (e.g. 'ssh host
cmd'), and by the dis wrapper before each installer runs, so exports written
here are available to subsequent installers in the same run. It is sourced
before bash_paths, so PATH entries can use the variables it exports. Use
'dis tools add-rc-path --path' for PATH entries.

` + rcSectionsHelp + `

Example:
  dis tools add-rc-env \
    --name "Editor default" \
    --content 'export EDITOR="${EDITOR:-vim}"'
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		return upsertRCSection("bash_env", rcContent)
	},
}

var addRCPathCmd = &cobra.Command{
	Use:   "add-rc-path",
	Short: "Upsert a named section in ~/rc/configs-generated/bash_paths",
	Long: `Upsert a named section in ~/rc/configs-generated/bash_paths.

bash_paths is for PATH entries. It is sourced by the dis wrapper before each
installer runs, so PATH additions written here are available to subsequent
installers in the same run. It is sourced after bash_env, so a dir can use a
variable exported there.

Each --path dir is prepended to PATH, and skipped if PATH already has it, so
shells started from another shell (tmux, herdr) don't repeat it. The first
--path ends up first in PATH. Write other exports with 'dis tools add-rc-env'.

` + rcSectionsHelp + `

Example:
  dis tools add-rc-path \
    --name "Mise path" \
    --path '$HOME/.local/share/mise/shims'
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		return upsertRCSection("bash_paths", tools.PathPrependContent(rcPaths))
	},
}

var addRCAliasesCmd = &cobra.Command{
	Use:   "add-rc-aliases",
	Short: "Upsert a named section in ~/rc/configs-generated/bash_aliases",
	Long: `Upsert a named section in ~/rc/configs-generated/bash_aliases.

bash_aliases is sourced by the dis wrapper before each installer runs.

Use --owner to lock the section to a package: only that package can overwrite
or remove it.

` + rcSectionsHelp + `

Examples:
  dis tools add-rc-aliases \
    --name 'ls aliases' \
    --owner 'common/eza' \
    --content "alias ls='eza --icons=auto'"
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		return upsertRCSection("bash_aliases", rcContent)
	},
}

var rmRCSectionCmd = &cobra.Command{
	Use:   "rm-rc-section",
	Short: "Remove a named section from a generated rc file",
	Long: `Remove a named section from a file in ~/rc/configs-generated:
bash_env, bash_paths, bash_aliases or bash_init.

Use this when a package stops providing a section it used to add, so the stale
section does not linger. Removing a section that is not present is a no-op. A
section locked with --owner can only be removed by the same owner.

Example:
  dis tools rm-rc-section --file bash_aliases --name 'Coder'
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		if !slices.Contains(rcstate.Files, rcFile) {
			return fmt.Errorf("--file must be one of %s, not %q", strings.Join(rcstate.Files, ", "), rcFile)
		}
		return updateRCState(func(st *rcstate.State) error { return st.Remove(rcFile, rcName, rcOwner) })
	},
}

var addHomeRCCmd = &cobra.Command{
	Use:   "add-home-rc",
	Short: "Upsert a named section in ~/.bashrc",
	Long: `Upsert a named section directly in ~/.bashrc.

Use this to wire the dotfiles .bashrc or similar top-level shell configuration
into the user's home ~/.bashrc. The file is created if it does not exist.

Example:
  dis tools add-home-rc \
    --name "bashrc" \
    --content 'if [ -f /path/to/dotfiles/.bashrc ]; then . /path/to/dotfiles/.bashrc; fi'
`,
	RunE: func(cmd *cobra.Command, _ []string) error {
		home, err := os.UserHomeDir()
		if err != nil {
			return fmt.Errorf("resolving home directory: %w", err)
		}
		return tools.AddRCSection(filepath.Join(home, ".bashrc"), rcName, rcContent, "")
	},
}

var (
	exportKey   string
	exportValue string
)

var exportEnvCmd = &cobra.Command{
	Use:   "export-env",
	Short: "Export a value (--key, --value) from an installer to the installers that run after it",
	RunE: func(cmd *cobra.Command, args []string) error {
		exportFile := os.Getenv("DIS_EXPORTS_FILE")
		if exportFile == "" {
			return errors.New("failed to export env variable: DIS_EXPORTS_FILE env variable is empty")
		}
		f, err := os.OpenFile(exportFile, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0644)
		if err != nil {
			return err
		}
		defer f.Close()

		_, err = fmt.Fprintf(f, "%s=%s\n", exportKey, exportValue)
		return err
	},
}

// ── GSettings ────────────────────────────────────────────────────────────────

var gsettingsSchemaDir string

var gsettingsKeepCmd = &cobra.Command{
	Use:   "gsettings-keep [--schemadir DIR] SCHEMA KEY VALUE",
	Short: "Set a GSettings key, unless someone already set it",
	Long: `Set KEY of SCHEMA to VALUE, like gsettings set, but only when nobody has set
the key: when dconf has no value for it. A key another tool also writes (a
theming tool sets opacity or colors) keeps that tool's value on every dis
config, and a key added to an installer later still gets its value on
machines installed before. render-config's keep, for GSettings.

VALUE is in GVariant text, as gsettings set takes it: 0.9, true, "'#181818'",
"['F12']". gsettings checks its type and range.

The key's dconf path comes from the schema's .gschema.xml, found in --schemadir,
then $XDG_DATA_HOME and $XDG_DATA_DIRS (glib-2.0/schemas). A relocatable
schema, which has no path, is an error. Nothing is printed.

Examples:
  dis tools gsettings-keep com.github.amezin.ddterm background-opacity 0.9
  dis tools gsettings-keep --schemadir ~/.local/share/gnome-shell/extensions/openbar@neuromorph/schemas \
    org.gnome.shell.extensions.openbar bgalpha 0.95
`,
	Args: cobra.ExactArgs(3),
	RunE: func(cmd *cobra.Command, args []string) error {
		cmd.SilenceUsage = true
		_, err := tools.GSettingsKeep(gsettingsSchemaDir, args[0], args[1], args[2])
		return err
	},
}

// ── Config templates ─────────────────────────────────────────────────────────

var renderConfigCmd = &cobra.Command{
	Use:   "render-config SRC DEST",
	Short: "Render a config template to DEST, keeping values other tools wrote in DEST",
	Long: `Render the Go text/template SRC to DEST, keeping values from DEST's current
content. Use it for configs that other tools also write (e.g. a theming tool
that sets the theme name or colors), which copying the file over would lose.

Template functions:
  keep PATH DEFAULT  The value at PATH in DEST, or DEFAULT (a string, number
                     or bool) when DEST does not exist or has no value there.
                     Rendered as a literal in DEST's format by its library,
                     e.g. "dark" in JSON, 'dark' in TOML, dark in YAML, and
                     3 or true as is. The value must be a leaf
                     (string, number, bool, date/time) or a flat array of
                     leaves, on one line; a table, or an array holding a
                     table or an array, is an error: keep each key instead.
                     YAML aliases are resolved: the value is written.
  has PATH           Whether DEST has a value at PATH (a table, an array or
                     a single value): false when DEST does not exist, has no value
                     there or the value is null. For {{ if has PATH }} blocks.

PATH: "." separates keys, and a key in double quotes is one key, dots and
spaces included (\" and \\ escape inside); an unquoted key can't hold
whitespace. The template's quotes only make the string keep receives, so
write a path holding quotes in backticks:
  {{ keep "palettes.custom.main_color" "#fff" }}      palettes -> custom -> main_color
  {{ keep ` + "`" + `"workbench.colorTheme"` + "`" + ` "Default Dark+" }}  the key workbench.colorTheme

A table only another tool writes goes in an if block listing its keys. {{-
drops the newline before the action, so the block, blank line included,
leaves nothing when DEST has no such table:
  # last line
  {{- if has "theme.custom" }}

  [theme.custom]
  accent = {{ keep "theme.custom.accent" "cyan" }}
  {{- end }}

DEST's format comes from its extension: .json, .toml, .yaml or .yml. DEST is
parsed only when the template calls keep or has, so a template without them
is a plain copy of SRC. A literal "{{" in SRC is written {{ "{{" }}.

DEST is left untouched when it can't be parsed or the template fails. It is
written atomically, parent dirs are created, and it keeps its file mode (0644
for a new file). A DEST symlink is kept and its target written, even when the
target does not exist yet.

See "Config templates" in docs/user-guide.md for more.

Example:
  # ulauncher.json.tmpl in the configs folder has the line
  #   "theme-name": {{ keep "theme-name" "dark" }}
  dis tools render-config "$DIS_CONFIG_FOLDER/ulauncher.json.tmpl" ~/.config/ulauncher/settings.json
`,
	Args: cobra.ExactArgs(2),
	RunE: func(cmd *cobra.Command, args []string) error {
		// The arguments are fine: an error from here on is not a usage error.
		cmd.SilenceUsage = true
		return tools.RenderConfig(args[0], args[1])
	},
}
