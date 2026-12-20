#!/usr/bin/env bash
set -euo pipefail
cat > /usr/share/psd/browsers/brave-origin <<'EOF'
DIRArr[0]="$XDG_CONFIG_HOME/BraveSoftware/Brave-Origin"
PSNAME="brave"
EOF
chmod 644 /usr/share/psd/browsers/brave-origin
echo "✔ Perfil brave-origin registrado no profile-sync-daemon!"
