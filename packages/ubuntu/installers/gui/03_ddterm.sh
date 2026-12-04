### -- Manifest
### provides: gui/ddterm
### depends_on: [gui/gnome-extensions]
### optional_env: [DDTERM_TOGGLE_KEY]
### distro: [ubuntu]
### -- End

# ddterm: a drop-down terminal for GNOME Shell, with tabs, native on Wayland.
# https://extensions.gnome.org/extension/3780/ddterm/
#
# Distro parameters (optional):
#   DDTERM_TOGGLE_KEY  the key that shows and hides it. Default F12.

if [[ "$XDG_SESSION_TYPE" == "tty" ]]; then
    echo "GUI install not available on tty session type"
    exit 0
fi

UUID=ddterm@amezin.github.com

# gext is installed by gui/gnome-extensions into ~/.local/bin. Appended, so the
# dis running this installer stays first for 'dis tools'.
export PATH=$PATH:$HOME/.local/bin

# Install only when it isn't there yet: on a machine where gui/gnome-extensions
# installed it (before this package existed), 'dis install gui/ddterm' changes
# nothing.
if [[ -n "${DIS_INSTALL:-}" ]] && ! gnome-extensions info "$UUID" &>/dev/null; then
  # The native install path needs a running GNOME session and a confirmation
  # dialog acked by the user, as in gui/gnome-extensions.
  read -p "To install the ddterm GNOME extension, you need to accept a confirmation. Are you ready? " -n 1 -r
  if [[ ! $REPLY =~ ^[Yy]$ ]]
  then
      # handle exits from shell or function but don't exit interactive shell
      [[ "$0" = "$BASH_SOURCE" ]] && exit 1 || return 1
  fi
  gext install "$UUID"

  # Compile its gsettings schema, so the settings below can reach it. The schema
  # name depends on the extension version (see ddterm_schema), copy whichever
  # it ships.
  sudo cp ~/.local/share/gnome-shell/extensions/$UUID/schemas/*.gschema.xml /usr/share/glib-2.0/schemas
  sudo glib-compile-schemas /usr/share/glib-2.0/schemas/
fi

# Config: always re-apply the settings.

# Get the ddterm GSettings schema.
# New versions use "org.gnome.shell.extensions.ddterm".
# Old versions use "com.github.amezin.ddterm".
ddterm_schema() {
    if gsettings list-schemas | grep -qx 'org.gnome.shell.extensions.ddterm'; then
        printf '%s\n' 'org.gnome.shell.extensions.ddterm'
    else
        printf '%s\n' 'com.github.amezin.ddterm'
    fi
}

SCHEMA=$(ddterm_schema)

# Colors and opacity: set only while nobody has (see gsettings-keep in
# docs/user-guide.md): 'dis config' keeps a change made by hand or by another
# tool, and a machine installed before still gets a value added here later. The foreground must be readable on its own: use-theme-colors is
# false below, so these colors are used as they are until something else sets
# them.
dis tools gsettings-keep "$SCHEMA" background-color "'#181818'"
dis tools gsettings-keep "$SCHEMA" foreground-color "'#d0cfcc'"
dis tools gsettings-keep "$SCHEMA" palette "['#171421', '#c01c28', '#26a269', '#a2734c', '#12488b', '#a347ba', '#2aa1b3', '#d0cfcc', '#5e5c64', '#f66151', '#33da7a', '#e9ad0c', '#2a7bde', '#c061cb', '#33c7de', '#ffffff']"
dis tools gsettings-keep "$SCHEMA" background-opacity 0.9

gsettings set $SCHEMA allow-hyperlink true
gsettings set $SCHEMA audible-bell false
gsettings set $SCHEMA backspace-binding 'ascii-delete'
gsettings set $SCHEMA bold-color '#000000'
gsettings set $SCHEMA bold-color-same-as-fg true
gsettings set $SCHEMA bold-is-bright false
gsettings set $SCHEMA cjk-utf8-ambiguous-width 'narrow'
gsettings set $SCHEMA command 'user-shell'
gsettings set $SCHEMA cursor-background-color '#000000'
gsettings set $SCHEMA cursor-blink-mode 'system'
gsettings set $SCHEMA cursor-colors-set false
gsettings set $SCHEMA cursor-foreground-color '#ffffff'
gsettings set $SCHEMA cursor-shape 'block'
gsettings set $SCHEMA custom-command ''
gsettings set $SCHEMA custom-font 'Monospace Regular 10'
gsettings set $SCHEMA ddterm-toggle-hotkey "['${DDTERM_TOGGLE_KEY:-F12}']"
gsettings set $SCHEMA delete-binding 'delete-sequence'
gsettings set $SCHEMA detect-urls true
gsettings set $SCHEMA detect-urls-as-is true
gsettings set $SCHEMA detect-urls-email true
gsettings set $SCHEMA detect-urls-file true
gsettings set $SCHEMA detect-urls-http true
gsettings set $SCHEMA detect-urls-news-man true
gsettings set $SCHEMA detect-urls-voip true
gsettings set $SCHEMA force-x11-gdk-backend false
gsettings set $SCHEMA hide-animation 'ease-in-quad'
gsettings set $SCHEMA hide-animation-duration 0.15000000000000000
gsettings set $SCHEMA hide-when-focus-lost false
gsettings set $SCHEMA hide-window-on-esc false
gsettings set $SCHEMA highlight-background-color '#000000'
gsettings set $SCHEMA highlight-colors-set false
gsettings set $SCHEMA highlight-foreground-color '#ffffff'
gsettings set $SCHEMA new-tab-button true
gsettings set $SCHEMA new-tab-front-button false
#gsettings set $SCHEMA notebook-border true
gsettings set $SCHEMA override-window-animation true
gsettings set $SCHEMA panel-icon-type 'toggle-and-menu-button'
gsettings set $SCHEMA pointer-autohide false
gsettings set $SCHEMA preserve-working-directory true
gsettings set $SCHEMA scroll-on-keystroke true
gsettings set $SCHEMA scroll-on-output false
gsettings set $SCHEMA scrollback-lines 10000
gsettings set $SCHEMA scrollback-unlimited false
gsettings set $SCHEMA shortcut-find "['<Ctrl><Shift>F']"
gsettings set $SCHEMA shortcut-find-next "['<Ctrl><Shift>G']"
gsettings set $SCHEMA shortcut-find-prev "['<Ctrl><Shift>H']"
gsettings set $SCHEMA shortcut-font-scale-decrease "['<Ctrl>minus']"
gsettings set $SCHEMA shortcut-font-scale-increase "['<Ctrl>plus']"
gsettings set $SCHEMA shortcut-font-scale-reset "['<Ctrl>0']"
gsettings set $SCHEMA shortcut-move-tab-next "['<Ctrl><Shift>Page_Down']"
gsettings set $SCHEMA shortcut-move-tab-prev "['<Ctrl><Shift>Page_Up']"
gsettings set $SCHEMA shortcut-next-tab "['<Ctrl>Page_Down']"
gsettings set $SCHEMA shortcut-page-close "['<Ctrl><Shift>q']"
gsettings set $SCHEMA shortcut-prev-tab "['<Ctrl>Page_Up']"
gsettings set $SCHEMA shortcut-switch-to-tab-1 "['<Alt>1']"
gsettings set $SCHEMA shortcut-switch-to-tab-10 "['<Alt>0']"
gsettings set $SCHEMA shortcut-switch-to-tab-2 "['<Alt>2']"
gsettings set $SCHEMA shortcut-switch-to-tab-3 "['<Alt>3']"
gsettings set $SCHEMA shortcut-switch-to-tab-4 "['<Alt>4']"
gsettings set $SCHEMA shortcut-switch-to-tab-5 "['<Alt>5']"
gsettings set $SCHEMA shortcut-switch-to-tab-6 "['<Alt>6']"
gsettings set $SCHEMA shortcut-switch-to-tab-7 "['<Alt>7']"
gsettings set $SCHEMA shortcut-switch-to-tab-8 "['<Alt>8']"
gsettings set $SCHEMA shortcut-switch-to-tab-9 "['<Alt>9']"
gsettings set $SCHEMA shortcut-terminal-copy "['<Ctrl><Shift>c']"
gsettings set $SCHEMA shortcut-terminal-paste "['<Ctrl><Shift>v']"
gsettings set $SCHEMA shortcut-toggle-maximize "['F11']"
gsettings set $SCHEMA shortcut-win-new-tab "['<Ctrl><Shift>n']"
gsettings set $SCHEMA shortcut-window-size-dec "['<Ctrl>Up']"
gsettings set $SCHEMA shortcut-window-size-inc "['<Ctrl>Down']"
gsettings set $SCHEMA shortcuts-enabled true
gsettings set $SCHEMA show-animation 'linear'
gsettings set $SCHEMA show-animation-duration 0.14999999999999999
gsettings set $SCHEMA show-scrollbar false
#gsettings set $SCHEMA tab-close-buttons true   # does not work on newer gnome
gsettings set $SCHEMA tab-expand true
#gsettings set $SCHEMA tab-label-ellipsize-mode 'none'   # does not work on newer gnome
# gsettings set $SCHEMA tab-label-width 0.10000000000000001 # does not work on newer gnome
gsettings set $SCHEMA tab-policy 'never'
gsettings set $SCHEMA tab-position 'bottom'
gsettings set $SCHEMA tab-show-shortcuts true
gsettings set $SCHEMA tab-switcher-popup true
gsettings set $SCHEMA text-blink-mode 'always'
gsettings set $SCHEMA theme-variant 'system'
gsettings set $SCHEMA transparent-background true
gsettings set $SCHEMA use-system-font true
# use-theme-colors false -> do not use color from system theme.
# This allows applications to set a palette for ddterm.
gsettings set $SCHEMA use-theme-colors false
gsettings set $SCHEMA window-above true
gsettings set $SCHEMA window-maximize true
gsettings set $SCHEMA window-monitor 'current'
gsettings set $SCHEMA window-monitor-connector ''
gsettings set $SCHEMA window-position 'top'
gsettings set $SCHEMA window-resizable false
gsettings set $SCHEMA window-size 1.0
gsettings set $SCHEMA window-skip-taskbar true
gsettings set $SCHEMA window-stick false
