#!/bin/sh
root=$(cd "$(dirname "$0")" && pwd)
hypr="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua"
cfg="$root/Data/Dynamic/config.json"
repo="${DOLPHIN_REPO:-/Dolphins}"
url="${DOLPHIN_URL:-https://github.com/sovakot/dolphins}"
note="${DOLPHIN_NOTE:-Dolphin: File Sharing as a file explorer, with confirm and progress}"
mode="${1:-}"
push=1
[ "$mode" = nopush ] && push=0
old="Data/Settings.txt
Backend/Glyph.qml
Dolphin Hypr AI/HyprAI.rs
Dolphin Hypr AI/Memory.txt
Interface/Binded/AI Model/Panel.rs
Interface/Binded/Dolphin Hyprland Settings/Panel.rs
Interface/Binded/Network Connections/Panel.rs
Interface/Hidden/Poodlebar/Poodle.rs
Interface/Hidden/Poodlebar/Widgets/Launcher.rs
Interface/Hidden/Poodlebar/Widgets/Pin.rs
Interface/Hidden/Sidebar/Side.rs
Interface/Hidden/Sidebar/Widgets/Movies.rs
Interface/Hidden/Sidebar/Widgets/Tetris.rs
Interface/Hidden/Touchpad/Brightness/Brightness.rs
Interface/Hidden/Touchpad/Sound/Sound.rs"
code="Backend
Interface
Dolphin Hypr AI
Dolphin.qml
Install.sh
Update.sh
packages.txt
hyprland.lua
config
system
Data/Context.txt
Data/Dynamic/Config.qml
Data/Static/backup.json
Data/Static/words.json
Data/Static/pinyin.json
Data/Static/apps.txt"
say() { printf '\n== %s\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }

clean() {
    [ -d "$1/y_" ] && rm -rf "$1/y_"
    printf '%s\n' "$old" | while IFS= read -r f; do
        [ -n "$f" ] && [ -f "$1/$f" ] && rm -f "$1/$f"
    done
    find "$1" -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null
    return 0
}

tidy() {
    [ -f "$1" ] || return 0
    grep -qE '^[[:space:]]*"(connections_(View|Rows|Motion|Icon|Radius|PanelColor|IconColor|BorderColor|HostColor)|updater_Icon|editor_Snap|editor_PanelStep)"[[:space:]]*:' "$1" || return 0
    sed -i -E '/^[[:space:]]*"(connections_(View|Rows|Motion|Icon|Radius|PanelColor|IconColor|BorderColor|HostColor)|updater_Icon|editor_Snap|editor_PanelStep)"[[:space:]]*:/d' "$1"
    sed -i -zE 's/,([[:space:]]*\}[[:space:]]*)$/\1/' "$1"
}

fresh() {
    [ -f "$1" ] || return 0
    m="$(dirname "$1")/share.v2"
    [ -f "$m" ] && return 0
    sed -i -E '/^[[:space:]]*"share_(FollowTheme|Title|Width|Height)"[[:space:]]*:/d' "$1"
    sed -i -zE 's/,([[:space:]]*\}[[:space:]]*)$/\1/' "$1"
    : > "$m"
}

pull() {
    have git || { echo "git is not installed."; exit 1; }
    src="$url"
    for d in "$root" "$repo"; do
        [ -d "$d/.git" ] || continue
        r=$(git -C "$d" remote get-url origin 2>/dev/null)
        [ -n "$r" ] && { src="$r"; break; }
    done
    tmp=$(mktemp -d) || exit 1
    say "Newest Dolphin from $src"
    git clone -q --depth 1 "$src" "$tmp/d" || { rm -rf "$tmp"; echo "The download did not work."; exit 1; }
    [ -f "$tmp/d/Dolphin.qml" ] || { rm -rf "$tmp"; echo "That copy is not Dolphin."; exit 1; }
    printf '%s\n' "$code" | while IFS= read -r f; do
        case "$f" in hyprland.lua|config|system) continue ;; esac
        [ -e "$tmp/d/$f" ] && printf '%s\n' "$f"
    done > "$tmp/list"
    (cd "$tmp/d" && tar -cf - -T "$tmp/list") | tar -xf - -C "$root" || { rm -rf "$tmp"; echo "The copy did not work."; exit 1; }
    rm -rf "$tmp"
    echo "Done."
    exec sh "$root/Update.sh" local
}

lua() {
    f="$1"
    [ -f "$f" ] || return 0
    mod='"SUPER'
    grep -qE '^[[:space:]]*local[[:space:]]+mainMod[[:space:]]*=' "$f" && mod='mainMod .. "'
    share=0
    shot=0
    rule=0
    grep -qF 'share:toggle' "$f" && share=1
    grep -qF 'snip:screen' "$f" && shot=1
    grep -qF 'dolphin-share' "$f" && rule=1
    t=$(mktemp) || return 1
    awk -v mod="$mod" -v share="$share" -v shot="$shot" -v rule="$rule" '
        function bind(keys, name) { return "hl.bind(" mod " + " keys "\", hl.dsp.global(\"" name "\"))" }
        /"dolphin-taskmanager"/ { tm = 1 }
        /^[[:space:]]*}\)/ { tm = 0 }
        /^[[:space:]]*size[[:space:]]*=.*snoopy\("(connections|media)_Width"/ { next }
        tm && /^[[:space:]]*size[[:space:]]*=[[:space:]]*"monitor_w\*0\.5 monitor_h\*0\.65",?[[:space:]]*$/ { next }
        { print }
        !share && /hl\.dsp\.global\("connections:toggle"\)/ && !/^[[:space:]]*--/ { print bind("SHIFT + Z", "share:toggle"); share = 1 }
        !shot && /hl\.dsp\.global\("snip:toggle"\)/ && !/^[[:space:]]*--/ { print bind("Print", "snip:screen"); shot = 1 }
        END {
            if (!share) print bind("SHIFT + Z", "share:toggle")
            if (!shot) print bind("Print", "snip:screen")
            if (!rule) print "\nhl.window_rule({\n    name   = \"dolphin-share\",\n    match  = { title = \"^dolphin-share$\" },\n    float  = true,\n    center = true,\n})"
        }' "$f" > "$t" || { rm -f "$t"; return 1; }
    if cmp -s "$t" "$f"; then rm -f "$t"; return 0; fi
    cp -p "$f" "$f.bak" && cat "$t" > "$f"
    rm -f "$t"
    echo "Changed $f (the old file is $f.bak)"
}

[ "$(id -u)" = 0 ] && { echo "Run this as your own user, not as root."; exit 1; }
[ -f "$root/Dolphin.qml" ] || { echo "Dolphin is not complete: $root/Dolphin.qml is missing."; exit 1; }
[ "$mode" = pull ] && pull

say "Old files"
clean "$root"
tidy "$cfg"
fresh "$cfg"
chmod +x "$root/Install.sh" "$root/Update.sh" "$root/Interface/Binded/File Sharing/Share.py" 2>/dev/null
echo "Done."

say "Keys in hyprland.lua"
if [ -f "$hypr" ]; then
    lua "$hypr"
    if grep -qsF "${root##*/}/Dolphin.qml" "$hypr"; then cp -p "$hypr" "$root/hyprland.lua"; else lua "$root/hyprland.lua"; fi
else
    lua "$root/hyprland.lua"
fi
echo "Super + Shift + Z opens File Sharing. Super + Print saves a screenshot."

if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
    q=qs
    have qs || q=quickshell
    if have "$q"; then
        say "Dolphin"
        pkill -u "$(id -u)" -x 'qs|quickshell' 2>/dev/null
        n=0
        while pgrep -u "$(id -u)" -x 'qs|quickshell' >/dev/null 2>&1 && [ "$n" -lt 40 ]; do sleep 0.05; n=$((n + 1)); done
        setsid -f "$q" -p "$root/Dolphin.qml" >/dev/null 2>&1
        echo "Started again."
    fi
fi

[ "$mode" = local ] && { printf '\nFinished.\n'; exit 0; }
[ "$repo" != "$root" ] && [ -d "$repo/.git" ] || { printf '\nNo git copy at %s. Finished.\n' "$repo"; exit 0; }
have git || { printf '\ngit is not installed. Finished.\n'; exit 0; }

say "Git copy $repo"
if [ -n "$(find "$repo" ! -user "$(id -un)" -print -quit 2>/dev/null)" ]; then
    echo "Some files in $repo belong to another user. Your password is needed one time."
    sudo chown -R "$(id -u):$(id -g)" "$repo" || exit 1
fi
clean "$repo"
tidy "$repo/Data/Dynamic/config.json"
list=$(mktemp) || exit 1
printf '%s\n' "$code" | while IFS= read -r f; do [ -e "$root/$f" ] && printf '%s\n' "$f"; done > "$list"
(cd "$root" && tar -cf - --exclude='*.bak' --exclude='__pycache__' -T "$list") | tar -xf - -C "$repo" || { rm -f "$list"; echo "The copy did not work."; exit 1; }
rm -f "$list"
git -C "$repo" add -A || exit 1
if git -C "$repo" diff --cached --quiet; then
    echo "Nothing new."
else
    git -C "$repo" commit -q -m "$note" || exit 1
    echo "Saved in git: $note"
fi
if [ "$push" = 1 ]; then
    git -C "$repo" push || git -C "$repo" push -u origin HEAD || { echo "The push did not work. Run: git -C $repo push"; exit 1; }
    echo "Pushed."
fi
printf '\nFinished.\n'
