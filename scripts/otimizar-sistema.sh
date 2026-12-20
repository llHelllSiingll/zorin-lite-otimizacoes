#!/usr/bin/env bash
# ==============================================================================
# Otimização Completa de Sistema - Lenovo Ideapad 320-15IKB + Zorin OS 18.2
# Hardware-alvo: Intel i5-7200U | 8 GB RAM | SSD Kingston A400 480 GB | HD 620 + 940MX
#
# Uso:
#   sudo ./otimizar-sistema.sh                # Modo interativo (pergunta opções extras)
#   sudo ./otimizar-sistema.sh --tudo         # Aplica todas as otimizações seguras automaticamente
#   sudo ./otimizar-sistema.sh --com-labwc    # Também instala labwc (Wayland leve para XFCE 4.20)
# ==============================================================================
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "ERRO: execute com sudo -> sudo $0 $*"
  exit 1
fi

AUTO_YES=false
INSTALL_LABWC=false
MASK_GPU_MANAGER=false
FAST_GRUB=false

for arg in "$@"; do
  case "$arg" in
    --tudo)
      AUTO_YES=true
      FAST_GRUB=true
      ;;
    --com-labwc)
      INSTALL_LABWC=true
      ;;
    --mascarar-gpu-manager)
      MASK_GPU_MANAGER=true
      ;;
    *)
      echo "Opção desconhecida: $arg"
      echo "Uso: sudo $0 [--tudo] [--com-labwc] [--mascarar-gpu-manager]"
      exit 1
      ;;
  esac
done

perguntar() {
  local msg="$1"
  local default="${2:-s}"
  if $AUTO_YES; then
    [[ "$default" == "s" ]]
    return
  fi
  local prompt="[S/n]"
  [[ "$default" == "n" ]] && prompt="[s/N]"
  read -r -p "$msg $prompt " resp
  resp="${resp:-$default}"
  [[ "${resp,,}" == "s" || "${resp,,}" == "y" ]]
}

BACKUP_DIR="/var/backups/ideapad320-opt"
mkdir -p "$BACKUP_DIR"

backup_once() {
  local src="$1"
  local name
  name="$(basename "$src")"
  if [[ -f "$src" && ! -f "$BACKUP_DIR/$name.bak" ]]; then
    cp -a "$src" "$BACKUP_DIR/$name.bak"
    echo "    Backup salvo: $BACKUP_DIR/$name.bak"
  fi
}

echo "======================================================================"
echo " Otimização Lenovo Ideapad 320-15IKB (Zorin OS 18.2 / Kernel $(uname -r))"
echo "======================================================================"

# ------------------------------------------------------------------------------
# 1. PACOTES ESSENCIAIS: ZRAM, EARLYOOM, IRQBALANCE, TLP, VA-API NON-FREE
# ------------------------------------------------------------------------------
echo ""
echo "==> [1/7] Instalando pacotes de desempenho (ZRAM, earlyoom, irqbalance, TLP, codecs Intel)..."
apt-get update -qq
PKGS=(
  systemd-zram-generator
  earlyoom
  irqbalance
  tlp
  intel-media-va-driver-non-free
)
if $INSTALL_LABWC || perguntar "Deseja instalar também o 'labwc' para habilitar a sessão XFCE Wayland super leve?" "n"; then
  PKGS+=(labwc)
fi

DEBIAN_FRONTEND=noninteractive apt-get install -y "${PKGS[@]}"

# ------------------------------------------------------------------------------
# 2. CONFIGURAÇÃO DO ZRAM (SWAP COMPRIMIDO EM RAM COM ZSTD)
# ------------------------------------------------------------------------------
echo ""
echo "==> [2/7] Configurando ZRAM (100% da RAM ~7,5 GB com compressão zstd e prioridade 100)..."
cat > /etc/systemd/zram-generator.conf <<'EOF'
# Gerado por otimizar-sistema.sh (Lenovo Ideapad 320-15IKB - 8 GB RAM)
# Comprime memória inativa dentro da própria RAM (muito mais rápido que SSD
# e evita desgaste no Kingston A400). O /swapfile em disco fica apenas como
# reserva de emergência (prioridade -1).
[zram0]
zram-size = ram
compression-algorithm = zstd
swap-priority = 100
EOF

systemctl daemon-reload
systemctl restart systemd-zram-setup@zram0.service

# ------------------------------------------------------------------------------
# 3. TUNING DE KERNEL (SYSCTL): ZRAM + SSD KINGSTON A400 SEM DRAM + REDE BBR
# ------------------------------------------------------------------------------
echo ""
echo "==> [3/7] Aplicando parâmetros de kernel otimizados (RAM, ZRAM, SSD A400 e rede BBR)..."
echo "tcp_bbr" > /etc/modules-load.d/bbr.conf
modprobe tcp_bbr || true

cat > /etc/sysctl.d/99-ideapad320-performance.conf <<'EOF'
# ==============================================================================
# Otimizações de Kernel - Lenovo Ideapad 320-15IKB (8 GB RAM + SSD Kingston A400)
# ==============================================================================

# --- Memória & ZRAM ---
# Prioriza enviar páginas inativas para o ZRAM (rápido, na RAM), mantendo RAM
# física livre para cache de disco e abertura rápida de programas.
vm.swappiness = 130

# ZRAM é memória RAM, não HD mecânico: desativa leitura antecipada (read-ahead)
# de 8 páginas para reduzir drasticamente a latência de swap.
vm.page-cluster = 0

# Mantém cache de diretórios e inodes (dentry/inode) na RAM por mais tempo
# -> abrir programas e navegar no Thunar fica visivelmente mais rápido.
vm.vfs_cache_pressure = 50

# Evita pausas abruptas de compactação de memória em desktops interativos.
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125

# --- SSD Kingston A400 (SATA sem cache DRAM) ---
# Limita acúmulo de escritas pendentes (32 MB início em background / 128 MB máx.)
# para eliminar engasgos de interface quando o SSD sem DRAM precisa esvaziar buffer.
vm.dirty_background_bytes = 33554432
vm.dirty_bytes = 134217728

# --- CPU / Latência / Energia ---
# Desativa NMI watchdog (economiza ciclos de CPU e bateria no i5-7200U).
kernel.nmi_watchdog = 0

# --- Rede mais responsiva ---
net.core.default_qdisc = fq_codel
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_fastopen = 3
EOF

sysctl --system >/dev/null

# ------------------------------------------------------------------------------
# 4. EARLYOOM & IRQBALANCE (ANTI-TRAVAMENTO E DISTRIBUIÇÃO DE INTERRUPÇÕES)
# ------------------------------------------------------------------------------
echo ""
echo "==> [4/7] Configurando earlyoom (proteção contra congelamento por falta de RAM) e irqbalance..."
backup_once /etc/default/earlyoom
cat > /etc/default/earlyoom <<'EOF'
# Protege o desktop XFCE contra travamento quando RAM + ZRAM ficam quase cheios.
# Encerra apenas o processo vilão (ex: aba pesada do navegador) antes de congelar o sistema.
EARLYOOM_ARGS="-r 3600 -m 5 -s 10 --avoid '(^|/)(init|systemd|Xorg|xfwm4|xfce4-session|xfce4-panel|lightdm)$' --prefer '(^|/)(brave|chrome|chromium|firefox|Web Content|electron)$'"
EOF

systemctl enable --now earlyoom.service
systemctl enable --now irqbalance.service

# ------------------------------------------------------------------------------
# 5. SSD KINGSTON A400: NOATIME, SCHEDULER NONE, TRIM E LIMITE DO JOURNALD
# ------------------------------------------------------------------------------
echo ""
echo "==> [5/7] Otimizando SSD Kingston A400 (noatime, scheduler, fstrim e journald)..."
backup_once /etc/fstab

# Adiciona noatime apenas na partição raiz / se ainda não existir
if ! grep -E '^[[:space:]]*[^#].*[[:space:]]/[[:space:]]+ext4[[:space:]]' /etc/fstab | grep -q 'noatime'; then
  sed -i -E 's|^([^#]+[[:space:]]/[[:space:]]+ext4[[:space:]]+)([^[:space:]]+)|\1noatime,\2|' /etc/fstab
  if findmnt --verify --tab-file /etc/fstab >/dev/null 2>&1; then
    echo "    Adicionado 'noatime' na partição / em /etc/fstab (validado com findmnt)."
  else
    echo "    AVISO: falha ao validar /etc/fstab; restaurando backup!"
    cp -a "$BACKUP_DIR/fstab.bak" /etc/fstab
  fi
else
  echo "    'noatime' já está configurado em /etc/fstab."
fi

# Regra udev: scheduler 'none' para SSD SATA/NVMe (menor latência em workloads desktop)
cat > /etc/udev/rules.d/60-ssd-scheduler.rules <<'EOF'
# Usa scheduler 'none' em SSDs (rotational==0) para reduzir latência de I/O
ACTION=="add|change", KERNEL=="sd[a-z]|nvme[0-9]n[0-9]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
EOF
udevadm control --reload-rules
udevadm trigger --subsystem-match=block || true

# Limita logs do systemd-journald a 50 MB (menos escritas no SSD)
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/50-size.conf <<'EOF'
[Journal]
SystemMaxUse=50M
RuntimeMaxUse=20M
EOF
systemctl restart systemd-journald

# Garante TRIM semanal ativo e executa agora
systemctl enable --now fstrim.timer
fstrim -av || true

# ------------------------------------------------------------------------------
# 6. ENERGIA E CPU (TLP + THERMALD PARA INTEL i5-7200U)
# ------------------------------------------------------------------------------
echo ""
echo "==> [6/7] Configurando TLP para desempenho máximo na tomada e agilidade na bateria..."
mkdir -p /etc/tlp.d
cat > /etc/tlp.d/01-ideapad320.conf <<'EOF'
# Lenovo Ideapad 320-15IKB (Intel i5-7200U - intel_pstate + thermald)
CPU_SCALING_GOVERNOR_ON_AC=performance
CPU_SCALING_GOVERNOR_ON_BAT=powersave

CPU_ENERGY_PERF_POLICY_ON_AC=performance
CPU_ENERGY_PERF_POLICY_ON_BAT=balance_performance

CPU_BOOST_ON_AC=1
CPU_BOOST_ON_BAT=1
CPU_HWP_DYN_BOOST_ON_AC=1
CPU_HWP_DYN_BOOST_ON_BAT=1

# Mantém GPU dedicada (NVIDIA 940MX / nouveau) suspensa quando ociosa
RUNTIME_PM_ON_AC=auto
RUNTIME_PM_ON_BAT=auto

# Evita engasgos de áudio e latência de Wi-Fi na tomada
SOUND_POWER_SAVE_ON_AC=0
WIFI_PWR_ON_AC=off
EOF

systemctl enable --now tlp.service
tlp start >/dev/null 2>&1 || true

# ------------------------------------------------------------------------------
# 7. VELOCIDADE DE BOOT E SERVIÇOS EM SEGUNDO PLANO
# ------------------------------------------------------------------------------
echo ""
echo "==> [7/7] Otimizando tempo de boot e serviços desnecessários..."

# Economiza ~5,6s no boot (não trava o boot esperando rede subir)
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true
systemctl mask NetworkManager-wait-online.service 2>/dev/null || true

# Modem celular 3G/4G não presente neste notebook
systemctl disable --now ModemManager.service 2>/dev/null || true

# gpu-manager.service gasta ~11,3s no boot!
# Só mascarar se NÃO estiver usando driver proprietário NVIDIA.
if ! lsmod | grep -q '^nvidia'; then
  if $MASK_GPU_MANAGER || perguntar "Mascarar 'gpu-manager.service'? (Economiza ~11,3s no boot; seguro usando Intel + nouveau. NÃO ative se pretende instalar driver proprietário NVIDIA)" "s"; then
    systemctl stop gpu-manager.service 2>/dev/null || true
    systemctl disable gpu-manager.service 2>/dev/null || true
    systemctl mask gpu-manager.service 2>/dev/null || true
    echo "    gpu-manager.service mascarado (~11,3s economizados no boot)."
  fi
fi

# Reduzir timeout do GRUB de 10s para 2s (mantém dual-boot Windows acessível)
if $FAST_GRUB || perguntar "Reduzir espera do GRUB de 10s para 2s para ligar mais rápido?" "s"; then
  backup_once /etc/default/grub
  sed -i -E 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/' /etc/default/grub
  update-grub
fi

# Serviços opcionais (só desativa se o usuário confirmar no modo interativo)
if ! $AUTO_YES; then
  if perguntar "Você NÃO usa impressora neste notebook? (Desativar CUPS economiza RAM e boot)" "n"; then
    systemctl disable --now cups.service cups-browsed.service 2>/dev/null || true
  fi
  if perguntar "Você NÃO usa Bluetooth neste notebook? (Desativar economiza RAM, boot e bateria)" "n"; then
    systemctl disable --now bluetooth.service 2>/dev/null || true
  fi
fi

echo ""
echo "======================================================================"
echo " ✔ OTIMIZAÇÃO DE SISTEMA CONCLUÍDA!"
echo "======================================================================"
echo "Status atual do ZRAM:"
zramctl || true
echo ""
echo "Swap ativo:"
swapon --show || true
echo ""
echo "Parâmetros aplicados:"
echo "  swappiness         = $(cat /proc/sys/vm/swappiness)"
echo "  page-cluster       = $(cat /proc/sys/vm/page-cluster)"
echo "  vfs_cache_pressure = $(cat /proc/sys/vm/vfs_cache_pressure)"
echo "  dirty_bytes        = $(cat /proc/sys/vm/dirty_bytes)"
echo "  scheduler sda      = $(cat /sys/block/sda/queue/scheduler)"
echo "  congestion_control = $(cat /proc/sys/net/ipv4/tcp_congestion_control)"
echo ""
echo ">>> Reinicie o notebook para aplicar noatime, boot otimizado e todos os ganhos! <<<"
