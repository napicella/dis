### -- Manifest
### provides: gui/openbar
### depends_on: [gui/gnome-extensions]
### distro: [ubuntu]
### -- End

# Open Bar themes the GNOME top bar and the shell pop-ups (quick settings,
# calendar, notifications).
#
# https://extensions.gnome.org/extension/6580/open-bar/
# https://github.com/neuromorph/openbar
#
# Colors are not set here: every color key (bar, menus, accent, candy palette)
# is left as it is, to be set by hand or by another tool. What this installer
# sets is the structural half of the look — bar type, geometry, opacity, radii,
# effects and which surfaces get themed — so that whatever palette is set lands
# on a consistent shape. The bar background's opacity is set only while nobody
# has: see "Bar background" below.
#
# Keys this installer never sets:
#   bgcolor* fgcolor bcolor hcolor boxcolor iscolor shcolor mbgcolor smbgcolor
#   dbgcolor mfgcolor mbcolor mhcolor mscolor mshcolor winbcolor accent-color
#   success-color warning-color destruct-color accent-override candy1..candy16
#   autofg-bar autofg-menu autohg-bar autohg-menu menustyle bguri trigger-reload
#   (plus their dark-/light- twins)

if [[ "$XDG_SESSION_TYPE" == "tty" ]]; then
    echo "GUI install not available on tty session type"
    exit 0
fi

# Install only when it isn't there yet: where it was installed before (by hand,
# or by this installer from the dotfiles), 'dis install gui/openbar' asks
# nothing and only applies the config.
if [[ -n "${DIS_INSTALL:-}" ]] && ! gnome-extensions info openbar@neuromorph &>/dev/null; then
  # gext is installed by gui/gnome-extensions into ~/.local/bin. Appended, so the
  # dis running this installer stays first for 'dis tools'.
  export PATH=$PATH:$HOME/.local/bin

  # Pause to assure user is ready to accept confirmations
  #
  # Same caveat as gui/gnome-extensions: the native install path needs a running
  # Gnome session and a confirmation dialog acked by the user.
  read -p "To install the Open Bar Gnome extension, you need to accept a confirmation. Are you ready? " -n 1 -r
  if [[ ! $REPLY =~ ^[Yy]$ ]]
  then
      # handle exits from shell or function but don't exit interactive shell
      [[ "$0" = "$BASH_SOURCE" ]] && exit 1 || return 1
  fi

  gext install openbar@neuromorph                                      # Customize the Gnome top bar and shell pop-ups: colors, transparency, borders, radius.

  # Compile the gsettings schema so the config below can reach
  # it without passing --schemadir on every call.
  sudo cp ~/.local/share/gnome-shell/extensions/openbar\@neuromorph/schemas/org.gnome.shell.extensions.openbar.gschema.xml /usr/share/glib-2.0/schemas/
  sudo glib-compile-schemas /usr/share/glib-2.0/schemas/
fi

# Config: always re-apply extension settings.

# Open Bar ships its schema inside the extension directory. The install step
# above copies it system-wide, but `dis config gui/openbar` may run on a host
# where the extension was installed by hand, so fall back to the local copy.
OPENBAR_SCHEMA='org.gnome.shell.extensions.openbar'
OPENBAR_SCHEMADIR="$HOME/.local/share/gnome-shell/extensions/openbar@neuromorph/schemas"

openbar_set() {
    if gsettings list-schemas | grep -qx "$OPENBAR_SCHEMA"; then
        gsettings set "$OPENBAR_SCHEMA" "$1" "$2"
    else
        gsettings --schemadir "$OPENBAR_SCHEMADIR" set "$OPENBAR_SCHEMA" "$1" "$2"
    fi
}

# openbar_keep sets a key only while nobody has, so a change made by hand or by
# another tool stays (see gsettings-keep in docs/user-guide.md).
openbar_keep() {
    if gsettings list-schemas | grep -qx "$OPENBAR_SCHEMA"; then
        dis tools gsettings-keep "$OPENBAR_SCHEMA" "$1" "$2"
    else
        dis tools gsettings-keep --schemadir "$OPENBAR_SCHEMADIR" "$OPENBAR_SCHEMA" "$1" "$2"
    fi
}

# Bar type and placement.
#
# Mainland is a single full-width bar flush against the screen edge. It differs
# from Floating by exactly one thing — Floating adds `margin` around the bar and
# rounds it — and it is what keeps the bar out of the way of maximized windows.
# Islands/Trilands split the bar into separate pills per button group.
openbar_set bartype 'Mainland'
openbar_set position 'Top'
openbar_set monitors 'all'
openbar_set height 35.0
# Only applied for Floating/Islands/Trilands, kept so switching type looks sane.
openbar_set margin 6.5
openbar_set hpad 1.0
openbar_set vpad 4.0

# Border and corners.
openbar_set bordertype 'solid'
openbar_set bwidth 2.0
openbar_set bradius 0
openbar_set radius-topleft true
openbar_set radius-topright true
openbar_set radius-bottomleft true
openbar_set radius-bottomright true
openbar_set width-top true
openbar_set width-bottom true
openbar_set width-left true
openbar_set width-right true

# Effects off: neon is the glow around the bar/border, heffect is the extra
# highlight on hovered buttons, gradient replaces the flat background.
openbar_set neon false
openbar_set shadow false
openbar_set heffect false
openbar_set gradient false
openbar_set gradient-direction 'vertical'

# Bar opacity. The colors these apply to are not set here. The background
# opacity is set below, under "Bar background".
openbar_set fgalpha 1.0
openbar_set balpha 0.85
openbar_set halpha 0.5
openbar_set shalpha 0.2
openbar_set boxalpha 0.0

# Pop-up geometry: quick settings, calendar, notifications.
openbar_set menu-radius 21.0
openbar_set notif-radius 10.0
openbar_set qtoggle-radius 50.0
openbar_set slider-height 4.0
openbar_set handle-border 3.0
openbar_set mbg-gradient false
# Use the secondary menu color (smbgcolor) for quick toggles, menu buttons and
# submenus. Without the override Open Bar derives it by mixing the menu
# background toward white, which washes a tinted menu out to grey.
openbar_set smbgoverride true

# Pop-up opacity.
openbar_set mbgalpha 0.95
openbar_set smbgalpha 0.95
openbar_set mbalpha 0.65
openbar_set mfgalpha 1.0
openbar_set mhalpha 0.35
openbar_set msalpha 0.7
openbar_set mshalpha 0.16

openbar_set set-overview false
openbar_set set-notifications true
openbar_set set-fullscreen false
openbar_set apply-menu-notif true
openbar_set apply-menu-shell true
openbar_set apply-accent-shell false
openbar_set apply-all-shell false
openbar_set apply-gtk false
openbar_set apply-flatpak false
openbar_set gtk-popover false
openbar_set traffic-light false
openbar_set winbwidth 0.0
openbar_set winbalpha 0.75
openbar_set card-hint 10
openbar_set headerbar-hint 0
openbar_set sidebar-hint 10
#openbar_set sidebar-transparency false

# Dash / dock styling, inert while ubuntu-dock is disabled by gui/gnome-extensions.
openbar_set dashdock-style 'Default'
openbar_set disize 48.0
openbar_set dborder true
openbar_set dshadow true
openbar_set dbradius 100.0
openbar_set dbgalpha 0.85

# Use the system font.
openbar_set font ''
openbar_set default-font 'Sans 12'

# Candy bar colors each panel button individually. The mode stays off.
openbar_set candybar false

# Open Bar can derive its own palette from the wallpaper. Leave that off: it
# would re-run on every wallpaper change and overwrite colors set by hand or by
# another tool.
openbar_set autotheme-refresh false
openbar_set set-yarutheme false

# Bar background: 95% opaque, the inner ("islands") background 70%. Set only
# while nobody has, so a change made by hand or by another tool stays through
# dis config.
openbar_keep bgalpha 0.95
openbar_keep bgalpha2 0.7
openbar_keep isalpha 0.95
openbar_keep wmaxbar false

# The look while a window is maximized, when wmaxbar is true (a bar look that
# changes with a maximized window): the background opaque, no glow, no border,
# the bar flush with the screen edge.
openbar_set bgalpha-wmax 0.95
openbar_set neon-wmax false
openbar_set border-wmax false
openbar_set cust-margin-wmax true
openbar_set margin-wmax 0.0

# trigger-reload is a toggle, not a flag: setting it to the value it already has
# emits no change signal and the stylesheet is not regenerated. Flip it.
if gsettings list-schemas | grep -qx "$OPENBAR_SCHEMA"; then
    RELOAD=$(gsettings get "$OPENBAR_SCHEMA" trigger-reload)
else
    RELOAD=$(gsettings --schemadir "$OPENBAR_SCHEMADIR" get "$OPENBAR_SCHEMA" trigger-reload)
fi
openbar_set trigger-reload "$([[ "$RELOAD" == "true" ]] && echo false || echo true)"
