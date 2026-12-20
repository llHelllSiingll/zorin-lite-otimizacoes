#!/usr/bin/env bash
# ==============================================================================
# Reversão Completa das Otimizações - Lenovo Ideapad 320-15IKB
# Uso:
#   ./reverter-otimizacoes.sh --visual       # Reverte apenas ajustes visuais (picom, blur, PrtSc)
#   ./reverter-otimizacoes.sh --usuario      # Reverte todos os ajustes de usuário (XFCE, visual, PSD)
#   sudo ./reverter-otimizacoes.sh --sistema # Reverte todos os ajustes de sistema
# ==============================================================================
set -euo pipefail

MODE="${1:-}"

if [[ "$MODE" == "--visual" ]]; then
  echo "==> Revertendo ajustes visuais (picom, transparência do painel/terminal, Alt+Tab e PrtSc)..."
  systemctl --user disable --now picom.service 2>/dev/null || true
  pkill -x picom 2>/dev/null || true
  rm -f "$HOME/.config/systemd/user/picom.service" "$HOME/.config/autostart/picom.desktop" "$HOME/.config/picom/picom.conf" "$HOME/.local/bin/iniciar-picom.sh" "$HOME/.config/gtk-3.0/gtk.css"
  systemctl --user daemon-reload 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/use_compositing -s true 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/cycle_preview -s false 2>/dev/null || true
  xfconf-query -c xfce4-panel -p /panels/panel-0/background-style -s 0 2>/dev/null || true
  xfconf-query -c xfce4-panel -p /panels/panel-0/background-rgba -r 2>/dev/null || true
  xfconf-query -c xfce4-terminal -p /background-mode -r 2>/dev/null || true
  xfconf-query -c xfce4-terminal -p /background-darkness -r 2>/dev/null || true
  xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/Print" -s "xfce4-screenshooter -f" 2>/dev/null || true
  xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Shift>Print" -s "xfce4-screenshooter -r" 2>/dev/null || true
  echo "✔ Ajustes visuais revertidos!"
  exit 0
fi

if [[ "$MODE" == "--usuario" ]]; then
  "$0" --visual || true
  echo "==> Revertendo ajustes de usuário (XFCE, organizador de janelas, PSD e Cortile)..."
  systemctl --user disable --now psd.service 2>/dev/null || true
  rm -rf "$HOME/.config/psd"
  gsettings reset org.gnome.software download-updates 2>/dev/null || true
  gsettings reset org.gnome.software allow-updates 2>/dev/null || true
  gsettings reset org.gnome.software download-updates-notify 2>/dev/null || true
  pkill -f '/.local/bin/organizador-janelas\.py' 2>/dev/null || true
  rm -f "$HOME/.config/autostart/organizador-janelas.desktop" "$HOME/.local/bin/organizador-janelas.py"
  pkill -x cortile 2>/dev/null || true
  rm -f "$HOME/.config/autostart/cortile.desktop" "$HOME/.local/bin/cortile"

  for item in \
    spice-vdagent.desktop \
    ubuntu-advantage-notification.desktop \
    org.gnome.Software.desktop \
    geoclue-demo-agent.desktop \
    com.zorin.desktop.agent-geoclue2-daemon.desktop \
    onboard-autostart.desktop \
    orca-autostart.desktop; do
    rm -f "$HOME/.config/autostart/$item"
  done

  # Restaura padrões originais do xfwm4 observados antes da otimização
  xfconf-query -c xfwm4 -p /general/show_frame_shadow -s true 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/show_popup_shadow -s true 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/vblank_mode -s auto 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/placement_ratio -s 20 2>/dev/null || true
  xfconf-query -c xfwm4 -p /general/wrap_windows -s true 2>/dev/null || true

  echo "✔ Ajustes de usuário revertidos!"
  exit 0
fi

if [[ "$MODE" == "--sistema" ]]; then
  if [[ "$EUID" -ne 0 ]]; then
    echo "ERRO: execute com sudo -> sudo $0 --sistema"
    exit 1
  fi
  BACKUP_DIR="/var/backups/ideapad320-opt"

  echo "==> Revertendo ajustes de sistema..."
  rm -f /etc/systemd/zram-generator.conf
  rm -f /etc/sysctl.d/99-ideapad320-performance.conf
  rm -f /etc/modules-load.d/bbr.conf
  rm -f /etc/udev/rules.d/60-ssd-scheduler.rules
  rm -f /etc/systemd/journald.conf.d/50-size.conf
  rm -f /etc/tlp.d/01-ideapad320.conf
  rm -f /etc/systemd/resolved.conf.d/10-cloudflare.conf
  rm -f /usr/share/psd/browsers/brave-origin

  [[ -f "$BACKUP_DIR/fstab.bak" ]] && cp -a "$BACKUP_DIR/fstab.bak" /etc/fstab
  [[ -f "$BACKUP_DIR/earlyoom.bak" ]] && cp -a "$BACKUP_DIR/earlyoom.bak" /etc/default/earlyoom
  if [[ -f "$BACKUP_DIR/grub.bak" ]]; then
    cp -a "$BACKUP_DIR/grub.bak" /etc/default/grub
    update-grub
  fi

  systemctl unmask NetworkManager-wait-online.service 2>/dev/null || true
  systemctl enable NetworkManager-wait-online.service 2>/dev/null || true
  systemctl unmask gpu-manager.service 2>/dev/null || true
  systemctl enable gpu-manager.service 2>/dev/null || true
  systemctl enable ModemManager.service 2>/dev/null || true
  systemctl enable rustdesk.service rsyslog.service kerneloops.service 2>/dev/null || true
  systemctl enable cups.service cups-browsed.service bluetooth.service 2>/dev/null || true

  systemctl daemon-reload
  sysctl --system >/dev/null
  systemctl restart systemd-journald
  systemctl restart systemd-resolved.service 2>/dev/null || true

  echo "✔ Ajustes de sistema revertidos! Reinicie o notebook para efeito completo."
  exit 0
fi

echo "Uso:"
echo "  $0 --usuario"
echo "  sudo $0 --sistema"
exit 1
