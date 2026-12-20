#!/usr/bin/env bash
# ==============================================================================
# Alternador de Layout de Barra (XFCE4 Panel) - Lenovo Ideapad 320-15IKB
# Modos:
#   --dock-mac              : Barra superior fina (26px: Data/Calendário + Notif. à esq.,
#                             Relógio puro no centro, Status à dir.)
#                             + Dock inferior flutuante arredondada (auto-oculta)
#   --dock-mac-fixa         : Igual acima, mas dock sempre visível (sem auto-ocultar)
#   --barra-dupla-inteira   : Barra superior fina (26px) + Barra inferior inteira centralizada (40px)
#   --original              : Restaura a barra única original na parte inferior (esquerda)
# ==============================================================================
set -euo pipefail

MODE="${1:-}"
BACKUP_DIR="$HOME/.local/share/ideapad320-opt-backup"
PANEL_XML="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
BACKUP_XML="$BACKUP_DIR/xfce4-panel-original.xml"
GTK_CSS="$HOME/.config/gtk-3.0/gtk.css"

mkdir -p "$BACKUP_DIR" "$HOME/.config/gtk-3.0"

if [[ ! -f "$BACKUP_XML" && -f "$PANEL_XML" ]]; then
  cp -a "$PANEL_XML" "$BACKUP_XML"
  echo "==> Backup original do painel salvo em: $BACKUP_XML"
fi

reiniciar_painel() {
  xfce4-panel -q 2>/dev/null || true
  sleep 0.6
  python3 -c "
import subprocess
subprocess.Popen(['xfce4-panel'], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, close_fds=True)
"
  sleep 1.4
}

if [[ "$MODE" == "--original" ]]; then
  if [[ ! -f "$BACKUP_XML" ]]; then
    echo "ERRO: Backup original não encontrado em $BACKUP_XML"
    exit 1
  fi
  rm -f "$GTK_CSS"
  xfce4-panel -q 2>/dev/null || true
  sleep 0.5
  pkill -x xfconfd 2>/dev/null || true
  sleep 0.3
  cp -a "$BACKUP_XML" "$PANEL_XML"
  reiniciar_painel
  echo "✔ Layout original restaurado!"
  exit 0
fi

if [[ "$MODE" != "--dock-mac" && "$MODE" != "--dock-mac-fixa" && "$MODE" != "--barra-dupla-inteira" ]]; then
  echo "Uso: $0 [--dock-mac | --dock-mac-fixa | --barra-dupla-inteira | --original]"
  exit 1
fi

echo "==> Aplicando layout: $MODE"
xfce4-panel -q 2>/dev/null || true
sleep 0.5

criar_sep() {
  local id="$1"
  local expand="$2"
  xfconf-query -c xfce4-panel -p "/plugins/plugin-${id}" -n -t string -s "separator"
  xfconf-query -c xfce4-panel -p "/plugins/plugin-${id}/style" -n -t uint -s 0
  xfconf-query -c xfce4-panel -p "/plugins/plugin-${id}/expand" -n -t bool -s "$expand"
}

criar_sep 11 false   # respiro esquerdo
criar_sep 12 true    # empurra relógio para o centro (esq -> centro)
criar_sep 4  true    # empurra status para a direita (centro -> dir)
criar_sep 13 false   # respiro direito

# Plugin 16: Data + Calendário (à esquerda na barra superior)
xfconf-query -c xfce4-panel -p /plugins/plugin-16 -n -t string -s "clock"
xfconf-query -c xfce4-panel -p /plugins/plugin-16/digital-layout -n -t uint -s 3
xfconf-query -c xfce4-panel -p /plugins/plugin-16/digital-time-font -n -t string -s "Inter SemiBold 9.5"
xfconf-query -c xfce4-panel -p /plugins/plugin-16/digital-time-format -n -t string -s " %a, %d %b "

# Plugin 17: Botão de energia/desligar (ícone nativo ZorinBlue-Light)
mkdir -p "$HOME/.config/xfce4/panel/launcher-17"
cat > "$HOME/.config/xfce4/panel/launcher-17/desligar.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Desligar / Reiniciar
Comment=Abre as opções de energia (Desligar, Reiniciar, Suspender, Sair)
Exec=xfce4-session-logout
Icon=system-shutdown-symbolic
Terminal=false
StartupNotify=false
EOF
xfconf-query -c xfce4-panel -p /plugins/plugin-17 -n -t string -s "launcher"
xfconf-query -c xfce4-panel -p /plugins/plugin-17/items -n -a -t string -s "desligar.desktop"

# Plugin 10: Relógio puro (no centro da barra superior, sem data)
xfconf-query -c xfce4-panel -p /plugins/plugin-10/digital-layout -n -t uint -s 3
xfconf-query -c xfce4-panel -p /plugins/plugin-10/digital-time-font -n -t string -s "Inter Bold 10"
xfconf-query -c xfce4-panel -p /plugins/plugin-10/digital-time-format -n -t string -s "  %R  "

# Ativa 2 painéis (panel-0 inferior + panel-1 superior)
xfconf-query -c xfce4-panel -p /panels -r -R 2>/dev/null || true
xfconf-query -c xfce4-panel -p /panels -n -t int -t int -s 0 -s 1

# ------------------------------------------------------------------------------
# PANEL-1: BARRA SUPERIOR FINA (26px)
# Esquerda: Desligar (17) + Data/Calendário (16) + Notificações (6)
# Centro:   Relógio puro (10)
# Direita:  Bandeja (5) + Indicator (7) + Som (8) + Energia (9)
# ------------------------------------------------------------------------------
xfconf-query -c xfce4-panel -p /panels/panel-1/position -n -t string -s "p=6;x=0;y=0"
xfconf-query -c xfce4-panel -p /panels/panel-1/position-locked -n -t bool -s true
xfconf-query -c xfce4-panel -p /panels/panel-1/mode -n -t uint -s 0
xfconf-query -c xfce4-panel -p /panels/panel-1/size -n -t uint -s 26
xfconf-query -c xfce4-panel -p /panels/panel-1/nrows -n -t uint -s 1
xfconf-query -c xfce4-panel -p /panels/panel-1/length -n -t uint -s 100
xfconf-query -c xfce4-panel -p /panels/panel-1/length-adjust -n -t bool -s true
xfconf-query -c xfce4-panel -p /panels/panel-1/enable-struts -n -t bool -s true
xfconf-query -c xfce4-panel -p /panels/panel-1/span-monitors -n -t bool -s false
xfconf-query -c xfce4-panel -p /panels/panel-1/autohide-behavior -n -t uint -s 0
xfconf-query -c xfce4-panel -p /panels/panel-1/icon-size -n -t uint -s 16
xfconf-query -c xfce4-panel -p /panels/panel-1/background-style -n -t int -s 1
xfconf-query -c xfce4-panel -p /panels/panel-1/background-rgba -n \
  -t double -t double -t double -t double \
  -s 0.955 -s 0.968 -s 0.985 -s 0.78

xfconf-query -c xfce4-panel -p /panels/panel-1/plugin-ids -n \
  -t int -t int -t int -t int -t int -t int -t int -t int -t int -t int -t int -t int \
  -s 11 -s 17 -s 16 -s 6 -s 12 -s 10 -s 4 -s 5 -s 7 -s 8 -s 9 -s 13

# ------------------------------------------------------------------------------
# PANEL-0: DOCK INFERIOR FLUTUANTE ARREDONDADA (ou barra dupla inteira)
# Menu Zorin (1) colado diretamente aos Ícones (3), fundo vidro unificado!
# ------------------------------------------------------------------------------
if [[ "$MODE" == "--dock-mac" || "$MODE" == "--dock-mac-fixa" ]]; then
  criar_sep 14 false
  criar_sep 15 false
  BOTTOM_LENGTH=1
  BOTTOM_SIZE=48
  BOTTOM_ICON=24
  BOTTOM_POS="p=10;x=683;y=768"
  BOTTOM_STRUTS=false
  if [[ "$MODE" == "--dock-mac" ]]; then
    BOTTOM_AUTOHIDE=2
  else
    BOTTOM_AUTOHIDE=0
  fi
else
  # --barra-dupla-inteira
  criar_sep 14 true
  criar_sep 15 true
  BOTTOM_LENGTH=100
  BOTTOM_SIZE=40
  BOTTOM_ICON=16
  BOTTOM_POS="p=8;x=0;y=768"
  BOTTOM_STRUTS=true
  BOTTOM_AUTOHIDE=0
fi

xfconf-query -c xfce4-panel -p /panels/panel-0/position -n -t string -s "$BOTTOM_POS"
xfconf-query -c xfce4-panel -p /panels/panel-0/position-locked -n -t bool -s true
xfconf-query -c xfce4-panel -p /panels/panel-0/mode -n -t uint -s 0
xfconf-query -c xfce4-panel -p /panels/panel-0/size -n -t uint -s "$BOTTOM_SIZE"
xfconf-query -c xfce4-panel -p /panels/panel-0/nrows -n -t uint -s 1
xfconf-query -c xfce4-panel -p /panels/panel-0/length -n -t uint -s "$BOTTOM_LENGTH"
xfconf-query -c xfce4-panel -p /panels/panel-0/length-adjust -n -t bool -s true
xfconf-query -c xfce4-panel -p /panels/panel-0/enable-struts -n -t bool -s "$BOTTOM_STRUTS"
xfconf-query -c xfce4-panel -p /panels/panel-0/span-monitors -n -t bool -s false
xfconf-query -c xfce4-panel -p /panels/panel-0/autohide-behavior -n -t uint -s "$BOTTOM_AUTOHIDE"
xfconf-query -c xfce4-panel -p /panels/panel-0/popdown-speed -n -t int -s 0
xfconf-query -c xfce4-panel -p /panels/panel-0/icon-size -n -t uint -s "$BOTTOM_ICON"
xfconf-query -c xfce4-panel -p /panels/panel-0/background-style -n -t int -s 1
xfconf-query -c xfce4-panel -p /panels/panel-0/background-rgba -n \
  -t double -t double -t double -t double \
  -s 0.955 -s 0.968 -s 0.985 -s 0.80

# Sem separador entre Menu (1) e Ícones (3) -> pílula única sem fenda!
xfconf-query -c xfce4-panel -p /panels/panel-0/plugin-ids -n \
  -t int -t int -t int -t int \
  -s 14 -s 1 -s 3 -s 15

reiniciar_painel
echo "✔ Layout '$MODE' aplicado!"
