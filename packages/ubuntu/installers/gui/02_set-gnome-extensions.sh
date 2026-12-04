### -- Manifest
### provides: gui/gnome-extensions
### depends_on: [gui/gnome-tweak-tool]
### distro: [ubuntu]
### -- End
# Quick guide on gnome extensions
#
# You can list installed extensions with:
# gext list
#
# Schema extensions allow to configure the extension config programmatically.
# To list schema extensions:
# gsettings list-schemas | grep extens
#
# Then you can find which config keys it supports with:
# gsettings list-keys org.gnome.shell.extensions.switcher
#
# or
# gsettings list-recursively org.gnome.shell.extensions.switcher

if [[ "$XDG_SESSION_TYPE" == "tty" ]]; then
    echo "GUI install not available on tty session type"
    exit 0
fi

if [[ -n "${DIS_INSTALL:-}" ]]; then
  sudo apt install -y gnome-shell-extension-manager pipx

  # Turn off default Ubuntu extensions
  # need to disable otherwise the shortcuts conflicts with apps
  gnome-extensions disable ubuntu-dock@ubuntu.com

  # Install the gnome-extension-cli (gext) [1]
  #
  # [1] https://github.com/essembeh/gnome-extensions-cli
  pipx install gnome-extensions-cli --system-site-packages
  # To start using getx from the remaining of the commands, we are going to explicitly add it to the path.
  export PATH=$HOME/.local/bin:$PATH

  # Pause to assure user is ready to accept confirmations
  #
  # In theory it should be possible to use gext --filesystem option which allows installing extensions without any Gnome
  # session running (over ssh for example or headless). Unfortunately that uses the non native way to install
  # Gnome extensions and does not always work. So for this works only if:
  # - this is running from a gnome session
  # - you are ready to ack the prompt that the Gnome shows when installing extensions.
  read -p "To install Gnome extensions, you need to accept some confirmations. Are you ready? " -n 1 -r
  if [[ ! $REPLY =~ ^[Yy]$ ]]
  then
      # handle exits from shell or function but don't exit interactive shell
      [[ "$0" = "$BASH_SOURCE" ]] && exit 1 || return 1
  fi

  gext install switcher@landau.fi                                      # Switch windows or launch applications quickly by typing, similar to Alfred/Albert.
  # gext install tactile@lundal.io                                     # Tile windows on a custom grid using your keyboard.
  gext install tilingshell@ferrarodomenico.com                         # Extend Gnome Shell with advanced tiling window management (https://extensions.gnome.org/extension/7065/tiling-shell/).
  gext install clipboard-indicator@tudmotu.com                         # Clipboard manager.

  # Compile gsettings schemas in order to be able to set extension configs
  # sudo cp ~/.local/share/gnome-shell/extensions/tactile@lundal.io/schemas/org.gnome.shell.extensions.tactile.gschema.xml /usr/share/glib-2.0/schemas/
  sudo cp ~/.local/share/gnome-shell/extensions/switcher@landau.fi/schemas/org.gnome.shell.extensions.switcher.gschema.xml /usr/share/glib-2.0/schemas/
  sudo cp ~/.local/share/gnome-shell/extensions/tilingshell\@ferrarodomenico.com/schemas/org.gnome.shell.extensions.tilingshell.gschema.xml /usr/share/glib-2.0/schemas
  sudo glib-compile-schemas /usr/share/glib-2.0/schemas/
fi

# Config: always re-apply extension settings.

# gext (gnome-extensions-cli, installed by pipx) lives in $HOME/.local/bin.
dis tools add-rc-path --name '$HOME/.local/bin path' --path '$HOME/.local/bin'

# Configure Switcher
gsettings set org.gnome.shell.extensions.switcher show-switcher "['<Super>home']"
gsettings set org.gnome.shell.extensions.switcher max-width-percentage 60
gsettings set org.gnome.shell.extensions.switcher font-size 20
gsettings set org.gnome.shell.extensions.switcher icon-size 32

# Configure tilingshell
gsettings set org.gnome.shell.extensions.tilingshell move-window-down "['<Super>Down']"
gsettings set org.gnome.shell.extensions.tilingshell move-window-left "['<Super>Left']"
gsettings set org.gnome.shell.extensions.tilingshell move-window-right "['<Super>Right']"
gsettings set org.gnome.shell.extensions.tilingshell move-window-up "['<Super>Up']"
gsettings set org.gnome.shell.extensions.tilingshell span-window-all-tiles "['<Super>slash']"
gsettings set org.gnome.shell.extensions.tilingshell enable-autotiling true
gsettings set org.gnome.shell.extensions.tilingshell inner-gaps 10
gsettings set org.gnome.shell.extensions.tilingshell outer-gaps 14
# Disable automaximize which maximizes the window when the window initial size covers
# almost all the screen (interferes with a 1 tile layout).
gsettings set org.gnome.mutter auto-maximize false

# Exclude apps from tilingshell autotiling (e.g. ulauncher would get tiled as a normal window).
# Tilingshell has no setting for it yet (https://github.com/domferr/tilingshell/issues/200),
# so patch the installed extension: an extension update wipes the patch, re-apply it with
# 'dis config gui/gnome-extensions', then log out and back in (Wayland) to reload the extension.
# Values are WM_CLASS names, compared lowercase. Find one with: Alt+F2, lg, Windows tab.
TILINGSHELL_AUTOTILE_EXCLUDE=(ulauncher)
tilingshell_manager=~/.local/share/gnome-shell/extensions/tilingshell@ferrarodomenico.com/components/tilingsystem/tilingManager.js
if [[ -f "$tilingshell_manager" ]]; then
  exclude_js=$(printf "'%s'," "${TILINGSHELL_AUTOTILE_EXCLUDE[@]}")
  # Drop a previous patch line (the list may have changed), then add it as the first line of _autoTile.
  sed -i '/dis: autotile-exclude/d' "$tilingshell_manager"
  sed -i -E "s|^( *)_autoTile\(([a-zA-Z_]+), ([a-zA-Z_]+)\) \{$|&\n\1  if ([${exclude_js%,}].includes((\2.get_wm_class() ?? '').toLowerCase())) return; // dis: autotile-exclude|" "$tilingshell_manager"
  if grep -q 'dis: autotile-exclude' "$tilingshell_manager"; then
    echo "tilingshell: autotiling disabled for ${TILINGSHELL_AUTOTILE_EXCLUDE[*]}, log out and back in to apply"
  else
    echo "WARNING: tilingshell autotile-exclude patch not applied: _autoTile not found in $tilingshell_manager" >&2
  fi
fi
