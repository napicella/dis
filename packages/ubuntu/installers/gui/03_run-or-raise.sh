### -- Manifest
### provides: gui/run-or-raise
### depends_on: [gui/gnome-extensions]
### optional_env: [RUN_OR_RAISE_SHORTCUTS, RUN_OR_RAISE_AUTO_MOVE]
### distro: [ubuntu]
### -- End

# Run or raise: shortcuts that raise an app's window, or launch the app when it
# has none. With layered shortcuts (Super+Space, then a letter) and GNOME's
# bundled Auto Move Windows, each app gets a key and its own workspace.
#
# https://extensions.gnome.org/extension/1336/run-or-raise/
# https://github.com/CZ-NIC/run-or-raise
#
# Distro parameters (optional), each the path of a file:
#   RUN_OR_RAISE_SHORTCUTS  the shortcuts, in run-or-raise's shortcuts.conf
#                           format. Default: run-or-raise/shortcuts.conf in this
#                           package's configs, which has none.
#   RUN_OR_RAISE_AUTO_MOVE  the workspace of each app, one app.desktop:N per
#                           line. Default: run-or-raise/auto-move.conf, empty,
#                           which leaves Auto Move Windows as it is.
#
# To remove it by hand:
#   gext uninstall run-or-raise@edvard.cz
#   rm -rf ~/.config/run-or-raise
#   gnome-extensions disable auto-move-windows@gnome-shell-extensions.gcampax.github.com
#   gsettings reset org.gnome.shell.extensions.auto-move-windows application-list

if [[ "$XDG_SESSION_TYPE" == "tty" ]]; then
    echo "GUI install not available on tty session type"
    exit 0
fi

UUID='run-or-raise@edvard.cz'
CONF_DIR="$HOME/.config/run-or-raise"

# Auto Move Windows ships with gnome-shell-extensions and moves new windows of
# an app (desktop file name) to a workspace (1-based). Only applies to windows
# created after it's enabled.
AUTO_MOVE_UUID='auto-move-windows@gnome-shell-extensions.gcampax.github.com'
AUTO_MOVE_SCHEMA='org.gnome.shell.extensions.auto-move-windows'

# The package's defaults, unless the distro gives its own files. Each default
# path stands alone on its line, so 'dis search configs' finds it.
SHORTCUTS="$DIS_CONFIG_FOLDER/run-or-raise/shortcuts.conf"
AUTO_MOVE="$DIS_CONFIG_FOLDER/run-or-raise/auto-move.conf"
[[ -n ${RUN_OR_RAISE_SHORTCUTS:-} ]] && SHORTCUTS=$RUN_OR_RAISE_SHORTCUTS
[[ -n ${RUN_OR_RAISE_AUTO_MOVE:-} ]] && AUTO_MOVE=$RUN_OR_RAISE_AUTO_MOVE
for file in "$SHORTCUTS" "$AUTO_MOVE"; do
    if [[ ! -f $file ]]; then
        echo "gui/run-or-raise: $file does not exist" >&2
        exit 1
    fi
done

# gext is installed by gui/gnome-extensions into ~/.local/bin. Appended, so the
# dis running this installer stays first for 'dis tools'.
export PATH=$PATH:$HOME/.local/bin

if [[ -n "${DIS_INSTALL:-}" ]]; then
  # Shortcuts switch to the app's workspace with it before launching the app
  if ! command -v wmctrl &>/dev/null; then
    sudo apt-get install -y wmctrl
  fi

  # Install only when it isn't there yet: where it was installed before,
  # 'dis install gui/run-or-raise' asks nothing.
  if ! gnome-extensions info "$UUID" &>/dev/null; then
    # The native install path needs a running GNOME session and a confirmation
    # dialog acked by the user, as in gui/gnome-extensions.
    read -p "To install the Run or raise GNOME extension, you need to accept a confirmation. Are you ready? " -n 1 -r
    if [[ ! $REPLY =~ ^[Yy]$ ]]
    then
        # handle exits from shell or function but don't exit interactive shell
        [[ "$0" = "$BASH_SOURCE" ]] && exit 1 || return 1
    fi
    gext install "$UUID"
  fi
fi

# Config: always re-apply.

patch_layered_regex() {
    # v31 (the last release for Gnome 42-44) passes the compiled RegExp back
    # into _allow_regex when entering a layer, which throws
    # `s.substr is not a function` and breaks every layered shortcut.
    # Backport of upstream 5f3e8bd5 (in v47, Gnome 45+): pass a RegExp
    # through as is.
    local ext_dir="$HOME/.local/share/gnome-shell/extensions/$UUID"
    local action_js="$ext_dir/lib/action.js"
    [[ "$(grep -Po '"version":\s*\K\d+' "$ext_dir/metadata.json")" == 31 ]] || return 0
    grep -q 's instanceof RegExp' "$action_js" && return 0
    sed -i 's|^\(\s*\)if (s.substr(0, 1) === "/"|\1if (s instanceof RegExp) {\n\1    return [s, "search"]\n\1} else if (s.substr(0, 1) === "/"|' \
        "$action_js"
    if ! grep -q 's instanceof RegExp' "$action_js"; then
        echo "Failed to patch $action_js for layered /regex/ shortcuts." >&2
        exit 1
    fi
}

# An extension update wipes the patch: apply it on every run
patch_layered_regex

mkdir -p "$CONF_DIR"
cp "$SHORTCUTS" "$CONF_DIR/shortcuts.conf"

# The Auto Move Windows list, as gsettings writes it: ['app.desktop:N', ...]
apps=()
while read -r line; do
    [[ -z $line || $line == \#* ]] && continue
    apps+=("'$line'")
done <"$AUTO_MOVE"
if ((${#apps[@]})); then
    gsettings set "$AUTO_MOVE_SCHEMA" application-list "[$(IFS=,; echo "${apps[*]}")]"
    gnome-extensions enable "$AUTO_MOVE_UUID"
fi

# The extension reads shortcuts.conf only when it starts
gnome-extensions disable "$UUID"
gnome-extensions enable "$UUID"
