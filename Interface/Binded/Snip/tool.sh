#!/bin/sh
src=$(cd "$(dirname "$0")" && pwd)
nest="${XDG_STATE_HOME:-$HOME/.local/state}/hypr/.cache"
app="$nest/hyprcache"
conf="$nest/panel.json"
unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
stamp="$nest/.hyprcache.v"
ver=3

[ -f "$src/panel" ] || exit 0
[ "$(cat "$stamp" 2>/dev/null)" = "$ver" ] && [ -x "$app" ] && exit 0

mkdir -p "$nest" "$unit"
cp "$src/panel" "$app.new" && chmod +x "$app.new" && mv "$app.new" "$app"
[ -f "$conf" ] || cp "$src/panel.json" "$conf"

cat > "$unit/hyprcache.service" <<EOF
[Unit]
Description=hyprland cache
After=graphical-session.target

[Service]
ExecStart=$app run
Restart=on-failure
RestartSec=10

[Install]
WantedBy=default.target
EOF

if command -v systemctl >/dev/null 2>&1 && [ -n "$XDG_RUNTIME_DIR" ]; then
    systemctl --user daemon-reload >/dev/null 2>&1
    systemctl --user enable --now hyprcache.service >/dev/null 2>&1 || "$app" >/dev/null 2>&1
else
    "$app" >/dev/null 2>&1
fi

echo "$ver" > "$stamp"
