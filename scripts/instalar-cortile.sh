#!/usr/bin/env bash
# ==============================================================================
# Instalador do Cortile (Auto-Tiling Dinâmico Leve para XFCE / X11)
# Organiza e ajusta automaticamente as janelas ao abrir programas (estilo Wayland
# / Hyprland), consumindo ~12 MB de RAM em cima do xfwm4 do Zorin OS Lite!
# Atalho padrão para ligar/desligar: Ctrl + Shift + T
# Não requer sudo.
# ==============================================================================
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
CONF_DIR="$HOME/.config/cortile"
AUTOSTART_DIR="$HOME/.config/autostart"
mkdir -p "$BIN_DIR" "$CONF_DIR" "$AUTOSTART_DIR"

echo "==> Buscando versão mais recente do Cortile (leukipp/cortile) para linux_amd64..."
URL="$(curl -fsSL https://api.github.com/repos/leukipp/cortile/releases/latest \
  | grep -oE 'https://[^"]+linux_amd64\.tar\.gz' | head -n 1)"

if [[ -z "$URL" ]]; then
  echo "ERRO: Não foi possível localizar o pacote linux_amd64.tar.gz no GitHub."
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Baixando: $URL"
curl -fsSL "$URL" -o "$TMP_DIR/cortile.tar.gz"
tar -xzf "$TMP_DIR/cortile.tar.gz" -C "$TMP_DIR"

install -m 755 "$TMP_DIR/cortile" "$BIN_DIR/cortile"
echo "==> Instalado em: $BIN_DIR/cortile"

# Cria configuração inicial enxuta se não existir
if [[ ! -f "$CONF_DIR/config.toml" ]]; then
  cat > "$CONF_DIR/config.toml" <<'EOF'
# Configuração otimizada para tela 1366x768 (Lenovo Ideapad 320-15IKB)
tiling_enabled = true
tiling_layout = "vertical-left"
tiling_gui = 1000
tiling_icon = [[0, 0, 0, 0], [0, 1, 1, 0], [0, 1, 1, 0], [0, 0, 0, 0]]

# Margens pequenas para aproveitar bem os 1366x768 pixels
window_gap_size = 4
window_masters_max = 1
window_slaves_max = 2
window_decoration = true

# Ignora janelas de diálogo / popups para não deformá-las
window_ignore = [
  ["nm-.*", ""],
  ["gcr.*", ""],
  ["polkit.*", ""],
  ["xfce4-.*", ""],
  ["pavucontrol", ""],
  ["galculator", ""],
  ["", "Preferences"],
  ["", "Preferências"]
]

proportion = 0.55
proportion_step = 0.05
proportion_min = 0.25
proportion_max = 0.75

# Atalhos úteis:
# Ctrl+Shift+T -> Ligar / Desligar organização automática na área de trabalho atual
# Ctrl+Shift+N -> Próximo layout (lado a lado, empilhado, tela cheia)
# Ctrl+Shift+L / H -> Aumentar / diminuir janela principal
[keys]
enable = "Control-Shift-1"
disable = "Control-Shift-2"
toggle = "Control-Shift-T"
reset = "Control-Shift-R"
cycle_next = "Control-Shift-N"
cycle_previous = "Control-Shift-P"
proportion_increase = "Control-Shift-L"
proportion_decrease = "Control-Shift-H"
window_next = "Control-Shift-J"
window_previous = "Control-Shift-K"
master_make = "Control-Shift-M"
EOF
  echo "==> Configuração criada em: $CONF_DIR/config.toml"
fi

# Autostart no XFCE
cat > "$AUTOSTART_DIR/cortile.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Cortile Auto-Tiling
Comment=Organização automática leve de janelas no XFCE
Exec=$BIN_DIR/cortile
Terminal=false
Hidden=false
X-GNOME-Autostart-enabled=true
EOF

echo "==> Iniciando Cortile em segundo plano..."
pkill -x cortile 2>/dev/null || true
nohup "$BIN_DIR/cortile" >/dev/null 2>&1 &

echo ""
echo "✔ Cortile instalado e ativo!"
echo "  - Ao abrir janelas, elas se encaixam automaticamente sem sobreposição."
echo "  - Pressione Ctrl+Shift+T para ligar/desligar o auto-tiling quando quiser."
echo "  - Pressione Ctrl+Shift+N para alternar o layout (vertical, horizontal, maximizado)."
echo "  - Para remover: pkill cortile && rm -f ~/.local/bin/cortile ~/.config/autostart/cortile.desktop"
