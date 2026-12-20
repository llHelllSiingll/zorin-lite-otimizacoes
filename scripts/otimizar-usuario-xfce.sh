#!/usr/bin/env bash
# ==============================================================================
# Otimizações de Usuário (XFCE / Zorin OS Lite) - Lenovo Ideapad 320-15IKB
# Não requer sudo. Cria backup automático antes de alterar qualquer ajuste.
# ==============================================================================
set -euo pipefail

BACKUP_DIR="$HOME/.local/share/ideapad320-opt-backup"
mkdir -p "$BACKUP_DIR" "$HOME/.config/autostart"

echo "==> [1/3] Salvando backup das configurações atuais do xfwm4..."
if [[ ! -f "$BACKUP_DIR/xfwm4-backup.txt" ]]; then
  xfconf-query -c xfwm4 -lv > "$BACKUP_DIR/xfwm4-backup.txt" 2>/dev/null || true
  echo "    Backup salvo em: $BACKUP_DIR/xfwm4-backup.txt"
else
  echo "    Backup inicial já existe em: $BACKUP_DIR/xfwm4-backup.txt (mantido intacto)"
fi

echo "==> [2/3] Otimizando o gerenciador de janelas XFWM4 (fluidez, posicionamento e leveza)..."
set_xfwm4() {
  local prop="$1"
  local type="$2"
  local val="$3"
  xfconf-query -c xfwm4 -p "$prop" -n -t "$type" -s "$val"
}

# Remove sombras de janela e popup (reduz carga na GPU Intel HD 620 e deixa resposta mais seca/rápida)
set_xfwm4 /general/show_frame_shadow bool false
set_xfwm4 /general/show_popup_shadow bool false
set_xfwm4 /general/show_dock_shadow bool false

# VSync xpresent: elimina tearing no X11 com latência menor que GLX no Intel HD 620
set_xfwm4 /general/vblank_mode string xpresent

# Posicionamento inteligente automático ao abrir janelas (evita sobreposição em até 100% da tela)
set_xfwm4 /general/placement_ratio int 100
set_xfwm4 /general/placement_mode string center

# Garante encaixe (tiling/snapping) automático ao arrastar janelas para bordas (estilo Windows)
set_xfwm4 /general/tile_on_move bool true
set_xfwm4 /general/snap_to_border bool true
set_xfwm4 /general/snap_to_windows bool true
set_xfwm4 /general/snap_width int 10
# Impede que arrastar para a borda mude de área de trabalho em vez de dividir a tela em 50%
set_xfwm4 /general/wrap_windows bool false
set_xfwm4 /general/wrap_workspaces bool false

# Garante feedback imediato ao arrastar/redimensionar
set_xfwm4 /general/box_move bool false
set_xfwm4 /general/box_resize bool false

echo "    XFWM4 otimizado com sucesso!"

echo "==> [3/3] Desativando programas desnecessários na inicialização da sessão..."
# Lista segura para hardware real (Lenovo Ideapad 320-15IKB sem touchscreen):
AUTOSTART_DISABLE=(
  "spice-vdagent.desktop"                         # Agente de máquina virtual SPICE (inútil em notebook real)
  "ubuntu-advantage-notification.desktop"         # Notificações do Ubuntu Pro
  "org.gnome.Software.desktop"                    # Loja GNOME rodando em background (~150-250 MB RAM)
  "geoclue-demo-agent.desktop"                    # Agente de geolocalização em background
  "com.zorin.desktop.agent-geoclue2-daemon.desktop" # Daemon de geolocalização
  "onboard-autostart.desktop"                     # Teclado virtual (tela não-touch)
  "orca-autostart.desktop"                        # Leitor de tela (remova se usar acessibilidade)
)

for item in "${AUTOSTART_DISABLE[@]}"; do
  if [[ -f "/etc/xdg/autostart/$item" ]]; then
    cat > "$HOME/.config/autostart/$item" <<EOF
[Desktop Entry]
Type=Application
Name=Disabled ($item)
Hidden=true
X-GNOME-Autostart-enabled=false
EOF
    echo "    Desativado no login: $item"
  fi
done

echo ""
echo "✔ Otimizações de usuário aplicadas!"
echo "  Dica: faça logout/login (ou reinicie após rodar otimizar-sistema.sh) para liberar a RAM dos autostarts."
