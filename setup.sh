#!/usr/bin/env bash
# PowerShell 7 look for the Ubuntu 26.04 terminal, Super+Shift+S screenshots, LinacOS,
# WhiteSur icons, thicker Firefox text, mouse and volume settings, sleep and shutdown keys,
# Vietnamese typing, and ONLYOFFICE.
# Usage: bash setup.sh   (safe to run again; asks for your password only if ibus-ngosen or ONLYOFFICE is missing)
set -euo pipefail

BLE_BUILD='ble-nightly-20261031+1529427'
BLE_SHA256='d80197ac0733872d1795134df8cd252d07f49813996312da0e40827e9abc451c'
WHITESUR_COMMIT='73d8040da51a9ed74e47c7366e7e9ff437601a5c'
NGOSEN_VERSION='1.14.0-1'
NGOSEN_SHA256='29ac14550b1d6a4fc13c5b9753356001e8471e932cea48ae24534022fbe48deb'

die() { echo "setup: $*" >&2; exit 1; }

# Writes stdin to a file, keeping the previous version once as <file>.bak.
install_file() {
    local new; new=$(mktemp -p "$tmp"); cat > "$new"
    mkdir -p "$(dirname "$1")"
    cmp -s "$new" "$1" && return
    if [[ -e $1 && ! -e $1.bak ]]; then cp -p "$1" "$1.bak"; fi
    cp "$new" "$1"; chmod 644 "$1"
}

[[ $EUID -ne 0 ]] || die 'run as your normal user, not root'
for cmd in ptyxis gnome-shell gsettings dconf gresource apt-get dpkg-deb snap curl tar xz fc-cache uuidgen glib-compile-schemas gtk-update-icon-cache; do
    command -v "$cmd" >/dev/null || die "$cmd is missing"
done
[[ $(gnome-shell --version) == *' 50.'* ]] || echo 'setup: the screenshot extension was only tested on GNOME 50 and may not load' >&2

data=${XDG_DATA_HOME:-$HOME/.local/share}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# Not ibus-unikey: it underlines each word and hides it from the app, so nothing gets suggested.
echo '== Vietnamese typing: Ngo Sen'
if [[ ! -e /usr/share/ibus/component/ngosen.xml ]]; then
    curl -fsSL -o "$tmp/ibus-ngosen.deb" "https://github.com/ngosen/ibus-ngosen/releases/download/ibus-ngosen-$NGOSEN_VERSION/ibus-ngosen_${NGOSEN_VERSION}_resolute_amd64.deb"
    echo "$NGOSEN_SHA256  $tmp/ibus-ngosen.deb" | sha256sum -c --quiet
    sudo apt-get update -q
    sudo apt-get install -y "$tmp/ibus-ngosen.deb"
fi
# Its own Ctrl+Shift would clash with ours, and its menu key is the backtick.
conf=${XDG_CONFIG_HOME:-$HOME/.config}/ngosen/ngosen.conf
[[ -e $conf ]] || printf 'ToggleKey=\nModeMenuKey=\n' | install_file "$conf"
sources=$(gsettings get org.gnome.desktop.input-sources sources)
case $sources in
    *"'ngosen'"*) ;;
    *"'Unikey'"*) gsettings set org.gnome.desktop.input-sources sources "${sources/Unikey/ngosen}" ;;
    *'[]') gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('ibus', 'ngosen')]" ;;
    *) gsettings set org.gnome.desktop.input-sources sources "${sources%]}, ('ibus', 'ngosen')]" ;;
esac

echo '== Office: ONLYOFFICE'
snap list onlyoffice-desktopeditors &>/dev/null || sudo snap install onlyoffice-desktopeditors

echo '== Font: Cascadia Code 12'
if [[ ! -e $data/fonts/cascadia/CascadiaCode.ttf ]]; then
    (cd "$tmp" && apt-get download -q fonts-cascadia-code) || die 'font download failed; run "sudo apt update" and try again'
    dpkg-deb -x "$tmp"/fonts-cascadia-code_*.deb "$tmp/font"
    mkdir -p "$data/fonts/cascadia"
    cp "$tmp"/font/usr/share/fonts/truetype/cascadia-code/CascadiaCode{,Italic}.ttf "$data/fonts/cascadia/"
    fc-cache -f "$data/fonts"
fi
gsettings set org.gnome.Ptyxis use-system-font false
gsettings set org.gnome.Ptyxis font-name 'Cascadia Code 12'

echo '== Terminal: Ctrl+C copies, Ctrl+V pastes'
# With nothing selected, Ctrl+C still stops the running program.
gsettings set org.gnome.Ptyxis.Shortcuts copy-clipboard '<ctrl>c'
gsettings set org.gnome.Ptyxis.Shortcuts paste-clipboard '<ctrl>v'

echo '== Colors: Campbell as on Windows'
gresource extract "$(command -v ptyxis)" /org/gnome/Ptyxis/palettes/campbell.palette |
    sed -e 's/^Name=.*/Name=Campbell Windows/' \
        -e '/^\[Dark\]/,$ {s/^Foreground=.*/Foreground=#cccccc/; s/^Cursor=.*/Cursor=#ffffff/}' |
    install_file "$data/org.gnome.Ptyxis/palettes/campbell-windows.palette"
profile=$(gsettings get org.gnome.Ptyxis default-profile-uuid | tr -d "'")
if [[ -z $profile ]]; then
    profile=$(uuidgen | tr -d -)
    gsettings set org.gnome.Ptyxis profile-uuids "['$profile']"
    gsettings set org.gnome.Ptyxis default-profile-uuid "$profile"
fi
dconf write "/org/gnome/Ptyxis/Profiles/$profile/palette" "'campbell-windows'"

echo '== Command colors and suggestions: ble.sh'
if [[ ! -r $HOME/.local/share/blesh/ble.sh ]]; then
    curl -fsSL -o "$tmp/ble.tar.xz" "https://github.com/akinomyoga/ble.sh/releases/download/nightly/${BLE_BUILD/+/%2B}.tar.xz"
    echo "$BLE_SHA256  $tmp/ble.tar.xz" | sha256sum -c --quiet
    mkdir "$tmp/ble" && tar -xJf "$tmp/ble.tar.xz" -C "$tmp/ble" --strip-components=1
    bash "$tmp/ble/ble.sh" --install "$HOME/.local/share" >/dev/null
fi
install_file "$HOME/.blerc" <<'EOF'
# PowerShell 7 (PSReadLine) default colors
ble-face -s syntax_command           fg=11
ble-face -s command_builtin          fg=11
ble-face -s command_builtin_dot      fg=11
ble-face -s command_alias            fg=11
ble-face -s command_function         fg=11
ble-face -s command_file             fg=11
ble-face -s command_keyword          fg=10
ble-face -s argument_option          fg=8
ble-face -s syntax_delimiter         fg=8
ble-face -s syntax_quoted            fg=6
ble-face -s syntax_quotation         fg=6
ble-face -s syntax_varname           fg=10
ble-face -s syntax_param_expansion   fg=10
ble-face -s syntax_comment           fg=2
ble-face -s auto_complete            fg=242,italic
ble-face -s varname_array            fg=10
ble-face -s varname_empty            fg=10
ble-face -s varname_export           fg=10
ble-face -s varname_expr             fg=10
ble-face -s varname_hash             fg=10
ble-face -s varname_new              fg=10
ble-face -s varname_number           fg=10
ble-face -s varname_readonly         fg=10
ble-face -s varname_transform        fg=10
ble-face -s varname_unset            fg=10
ble-face -s syntax_error             fg=11
ble-face -s filename_directory        underline,fg=15
ble-face -s filename_directory_sticky underline,fg=15
ble-face -s filename_executable       underline,fg=15
ble-face -s filename_link             underline,fg=15
ble-face -s filename_other            underline,fg=15
ble-face -s command_directory         underline,fg=15
ble-face -s syntax_tilde              fg=15
EOF
line='[[ $- == *i* && -r ~/.local/share/blesh/ble.sh ]] && source -- ~/.local/share/blesh/ble.sh'
grep -qxF -- "$line" "$HOME/.bashrc" 2>/dev/null || printf '\n%s\n' "$line" >> "$HOME/.bashrc"

echo '== Image paste in Claude Code: wl-paste'
if ! command -v wl-paste >/dev/null && [[ ! -x $HOME/.local/bin/wl-paste ]]; then
    (cd "$tmp" && apt-get download -q wl-clipboard) || die 'wl-clipboard download failed; run "sudo apt update" and try again'
    dpkg-deb -x "$tmp"/wl-clipboard_*.deb "$tmp/clip"
    install -Dm755 "$tmp/clip/usr/bin/wl-paste" "$HOME/.local/bin/wl-paste"
fi

echo '== Screenshots: Super+Shift+S, taken when the drag ends'
ext=$data/gnome-shell/extensions/snip-on-release@local
install_file "$ext/metadata.json" <<'EOF'
{
  "uuid": "snip-on-release@local",
  "name": "Snip on Release",
  "description": "Takes the screenshot as soon as the selection drag ends.",
  "shell-version": ["50"]
}
EOF
install_file "$ext/extension.js" <<'EOF'
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class SnipOnRelease extends Extension {
    enable() {
        const ui = Main.screenshotUI, area = ui._areaSelector;

        ui.connectObject('notify::visible', () => {
            if (ui.visible && ui._shotButton.checked)
                this._clearZone();
        }, this);
        ui._castButton.connectObject('notify::checked', () => {
            if (this._cleared && ui._castButton.checked)
                this._defaultZone();
        }, this);
        area.connectObject(
            'drag-started', () => this._showHandles(true),
            'drag-ended', () => {
                // Screen recording uses the same selector and must keep its button.
                if (ui._shotButton.checked)
                    ui._onCaptureButtonClicked().catch(logError);
            }, this);
    }

    disable() {
        const ui = Main.screenshotUI;
        ui.disconnectObject(this);
        ui._castButton.disconnectObject(this);
        ui._areaSelector.disconnectObject(this);
        if (this._cleared)
            this._defaultZone();
    }

    // One on-screen pixel, not an empty area: Enter still captures whatever is set.
    _clearZone() {
        const area = Main.screenshotUI._areaSelector;
        area._startX = area._startY = area._lastX = area._lastY = 0;
        area._updateSelectionRect();
        this._showHandles(false);
    }

    _defaultZone() {
        const area = Main.screenshotUI._areaSelector;
        area._startX = -1; // out of bounds makes reset() pick the default zone
        area.reset();
        this._showHandles(true);
    }

    _showHandles(show) {
        const area = Main.screenshotUI._areaSelector;
        this._cleared = !show;
        for (const h of ['_topLeftHandle', '_topRightHandle', '_bottomLeftHandle', '_bottomRightHandle'])
            area[h].visible = show;
    }
}
EOF

echo '== Shift+Enter: new line in Claude Code'
ext=$data/gnome-shell/extensions/shift-enter@local
install_file "$ext/metadata.json" <<'EOF'
{
  "uuid": "shift-enter@local",
  "name": "Shift+Enter in Ptyxis",
  "description": "Sends Ctrl+J for Shift+Enter, which Ptyxis cannot tell from Enter.",
  "shell-version": ["50"]
}
EOF
install_file "$ext/extension.js" <<'EOF'
import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class ShiftEnter extends Extension {
    enable() {
        const seat = Clutter.get_default_backend().get_default_seat();
        this._keyboard = seat.create_virtual_device(Clutter.InputDeviceType.KEYBOARD_DEVICE);
        global.display.connectObject(
            'notify::focus-window', () => this._sync(),
            'accelerator-activated', (_display, action) => {
                if (action === this._action)
                    this._sendCtrlJ();
            }, this);
        this._sync();
    }

    disable() {
        global.display.disconnectObject(this);
        this._ungrab();
        this._keyboard = null;
    }

    // Grabbed only while Ptyxis has focus, so other apps keep their own Shift+Enter.
    _sync() {
        if (global.display.focus_window?.get_wm_class() !== 'org.gnome.Ptyxis') {
            this._ungrab();
            return;
        }
        if (this._action)
            return;
        this._action = global.display.grab_accelerator('<Shift>Return', Meta.KeyBindingFlags.NONE);
        if (this._action)
            Main.wm.allowKeybinding(Meta.external_binding_name_for_action(this._action), Shell.ActionMode.NORMAL);
    }

    _ungrab() {
        if (this._action)
            global.display.ungrab_accelerator(this._action);
        this._action = 0;
    }

    // Shift stays down: releasing it here leaves it stuck afterwards.
    _sendCtrlJ() {
        const {PRESSED, RELEASED} = Clutter.KeyState;
        const keys = [
            [Clutter.KEY_Control_L, PRESSED], [Clutter.KEY_j, PRESSED],
            [Clutter.KEY_j, RELEASED], [Clutter.KEY_Control_L, RELEASED],
        ];
        for (const [key, state] of keys)
            this._keyboard.notify_keyval(GLib.get_monotonic_time(), key, state);
    }
}
EOF

echo '== Ctrl+Shift: Vietnamese on and off'
ext=$data/gnome-shell/extensions/ctrl-shift@local
install_file "$ext/metadata.json" <<'EOF'
{
  "uuid": "ctrl-shift@local",
  "name": "Ctrl+Shift switches keyboard",
  "description": "Switches the input source when Ctrl+Shift is pressed and released alone.",
  "shell-version": ["50"]
}
EOF
install_file "$ext/extension.js" <<'EOF'
import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import {getInputSourceManager} from 'resource:///org/gnome/shell/ui/status/keyboard.js';

const {CONTROL_MASK, SHIFT_MASK, MOD1_MASK, MOD4_MASK} = Clutter.ModifierType;
const BOTH = CONTROL_MASK | SHIFT_MASK;

// GNOME's own Ctrl+Shift binding fires on press, so Ctrl+Shift+C would switch too.
// This one waits for the release and gives up if any other key or button came first.
export default class CtrlShift extends Extension {
    enable() {
        this._held = 0;
        this._monitor = global.backend.get_core_idle_monitor();
        this._keymap = Clutter.get_default_backend().get_default_seat().get_keymap();
        this._keymap.connectObject('state-changed', () => this._modifiersChanged(), this);
    }

    disable() {
        this._keymap.disconnectObject(this);
        this._disarm();
        this._keymap = this._monitor = null;
    }

    _modifiersChanged() {
        const before = this._held;
        this._held = global.get_pointer()[2] & (BOTH | MOD1_MASK | MOD4_MASK);
        const released = this._armed && (this._held & ~BOTH) === 0 && this._held !== BOTH;
        this._disarm();
        if (released)
            this._switch();
        else if (this._held === BOTH && (before === CONTROL_MASK || before === SHIFT_MASK))
            this._arm();
    }

    _arm() {
        this._armed = true;
        // The key press that brought us here reports activity again a few ms later.
        this._delay = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 20, () => {
            this._delay = 0;
            this._watchActivity();
            return GLib.SOURCE_REMOVE;
        });
    }

    _watchActivity() {
        const [x, y] = global.get_pointer();
        this._watch = this._monitor.add_user_active_watch(() => {
            this._watch = 0;
            const [nowX, nowY] = global.get_pointer();
            if (nowX !== x || nowY !== y)
                this._watchActivity(); // only the pointer moved
            else
                this._armed = false;
        });
    }

    _disarm() {
        this._armed = false;
        if (this._delay)
            GLib.source_remove(this._delay);
        if (this._watch)
            this._monitor.remove_watch(this._watch);
        this._delay = this._watch = 0;
    }

    _switch() {
        const manager = getInputSourceManager();
        const sources = Object.values(manager.inputSources);
        const next = (sources.indexOf(manager.currentSource) + 1) % sources.length;
        sources[next]?.activate(true);
    }
}
EOF

echo '== WhiteSur icons follow light and dark'
ext=$data/gnome-shell/extensions/icon-mode@local
install_file "$ext/metadata.json" <<'EOF'
{
  "uuid": "icon-mode@local",
  "name": "WhiteSur follows light and dark",
  "description": "Uses WhiteSur-light in light mode and WhiteSur-dark in dark mode.",
  "shell-version": ["50"]
}
EOF
install_file "$ext/extension.js" <<'EOF'
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class IconMode extends Extension {
    enable() {
        this._desktop = new Gio.Settings({schema_id: 'org.gnome.desktop.interface'});
        this._ours = this._icons.startsWith('WhiteSur');
        this._desktop.connectObject(
            'changed::color-scheme', () => this._wait(),
            'changed::icon-theme', () => this._wait(), this);
        this._sync();
    }

    disable() {
        this._desktop.disconnectObject(this);
        if (this._timer)
            GLib.source_remove(this._timer);
        this._desktop = this._timer = this._dark = null;
    }

    get _icons() {
        return this._desktop.get_string('icon-theme');
    }

    // Ubuntu's switch may also bring its own icons back, just before or after the mode changes.
    _wait() {
        if (this._timer)
            GLib.source_remove(this._timer);
        this._timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 300, () => {
            this._timer = null;
            this._sync();
            return GLib.SOURCE_REMOVE;
        });
    }

    _sync() {
        const dark = this._desktop.get_string('color-scheme') === 'prefer-dark';
        if (this._ours && dark !== this._dark)
            this._desktop.set_string('icon-theme', dark ? 'WhiteSur-dark' : 'WhiteSur-light');
        this._dark = dark;
        this._ours = this._icons.startsWith('WhiteSur');
    }
}
EOF

# Adds one entry to a GSettings string list, keeping the others.
add_to_list() {
    local cur; cur=$(gsettings get "$1" "$2")
    case $cur in
        *"'$3'"*) ;;
        '@as []' | '[]') gsettings set "$1" "$2" "['$3']" ;;
        *) gsettings set "$1" "$2" "${cur%]}, '$3']" ;;
    esac
}
add_to_list org.gnome.shell enabled-extensions snip-on-release@local
add_to_list org.gnome.shell enabled-extensions shift-enter@local
add_to_list org.gnome.shell enabled-extensions ctrl-shift@local
add_to_list org.gnome.shell enabled-extensions icon-mode@local
# Comes with Ngo Sen: GNOME 50.0 to 50.3 drops the keys it sends.
add_to_list org.gnome.shell enabled-extensions forward-keys@ngosen.github.io
add_to_list org.gnome.shell.keybindings show-screenshot-ui '<Shift><Super>s'

echo '== Desktop look: LinacOS'
if [[ ! -d $data/gnome-shell/extensions/linacos@ndhuy05 ]]; then
    curl -fsSL -o "$tmp/linacos.tar.gz" https://github.com/ndhuy05/LinacOS/archive/refs/heads/main.tar.gz
    mkdir "$tmp/linacos" && tar -xzf "$tmp/linacos.tar.gz" -C "$tmp/linacos" --strip-components=1
    bash "$tmp/linacos/install.sh" >/dev/null
fi
css=${XDG_CONFIG_HOME:-$HOME/.config}/gtk-4.0/gtk.css
if ! grep -qF 'LinacOS paints over the terminal palette' "$css"; then
    cat >> "$css" <<'EOF'
@media (prefers-color-scheme: dark) {
  /* LinacOS paints over the terminal palette. */
  window.csd .window-contents.window-contents { background-color: #0c0c0c; }
  vte-terminal { background: none; }
}
EOF
fi

# After LinacOS, whose installer picks the Yaru icons.
echo '== Icons: WhiteSur, alternative version'
icons=$HOME/.local/share/icons
if [[ ! -d $icons/WhiteSur-dark ]]; then
    curl -fsSL -o "$tmp/whitesur.tar.gz" "https://github.com/vinceliuice/WhiteSur-icon-theme/archive/$WHITESUR_COMMIT.tar.gz"
    mkdir "$tmp/whitesur" && tar -xzf "$tmp/whitesur.tar.gz" -C "$tmp/whitesur" --strip-components=1
    bash "$tmp/whitesur/install.sh" -a -d "$icons" >/dev/null
fi
# WhiteSur's Ptyxis icon is green. Put a white > and _ on the black-framed screen of its Alacritty icon.
apps=$icons/WhiteSur/apps/scalable
prompt='<path fill="#fff" d="M3.79 3.67l1.81 1v.42l-1.81 1v-.54l1.31-.68-1.31-.65zM6.19 6.39h2.08v.44h-2.08z"/>'
sed "s|<g fill-rule.*|$prompt</svg>|" "$apps/alacritty.svg" | install_file "$apps/org.gnome.Ptyxis.svg"
for theme in WhiteSur{,-light,-dark}; do gtk-update-icon-cache -qf "$icons/$theme"; done
mode=light; [[ $(gsettings get org.gnome.desktop.interface color-scheme) != "'prefer-dark'" ]] || mode=dark
gsettings set org.gnome.desktop.interface icon-theme "WhiteSur-$mode"

echo '== Firefox: thicker website text'
launcher=/var/lib/snapd/desktop/applications/firefox_firefox.desktop
# Running the snap once creates its settings folder.
[[ ! -e $launcher || -e $HOME/snap/firefox/current ]] || snap run --shell firefox -c true || true
if [[ -e $launcher && -e $HOME/snap/firefox/current ]]; then
    darken='500,500,1000,400,1667,400,2333,0'
    sed "s#^Exec=/snap/bin/firefox#Exec=env \"FREETYPE_PROPERTIES=autofitter:no-stem-darkening=0 autofitter:darkening-parameters=$darken cff:no-stem-darkening=0 cff:darkening-parameters=$darken\" /snap/bin/firefox#" "$launcher" |
        install_file "$data/applications/firefox_firefox.desktop"
    install_file "$HOME/snap/firefox/current/.config/fontconfig/conf.d/60-windows-fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <!-- Websites ask for these Windows fonts; without a stand-in they get the thin Nimbus Sans. -->
  <match><test name="family"><string>Segoe UI</string></test><edit name="family" mode="assign" binding="strong"><string>Noto Sans</string></edit></match>
  <match><test name="family"><string>Helvetica</string></test><edit name="family" mode="assign" binding="strong"><string>Noto Sans</string></edit></match>
</fontconfig>
EOF
else
    echo 'setup: skipped, because the Firefox snap is missing or was never opened; open it once and run this again' >&2
fi

echo '== Mouse acceleration off, volume keys 2% per press'
gsettings set org.gnome.desktop.peripherals.mouse accel-profile 'flat'
gsettings set org.gnome.settings-daemon.plugins.media-keys volume-step 2

echo '== Super+L sleeps, Alt+F4 shuts down, Super+Q closes a window'
# GNOME uses these keys to lock and to close a window, and a key can only do one thing.
gsettings set org.gnome.settings-daemon.plugins.media-keys screensaver '[]'
gsettings set org.gnome.desktop.wm.keybindings close "['<Super>q']"
gsettings set org.gnome.settings-daemon.plugins.media-keys suspend "['<Super>l']"
gsettings set org.gnome.settings-daemon.plugins.media-keys shutdown "['<Alt>F4']"

echo 'Done. Log out and back in to finish.'
