#!/usr/bin/env bash
# ==============================================================================
# Otimizações Extras de Sistema - Lenovo Ideapad 320-15IKB + Zorin OS 18.2
# - Instala profile-sync-daemon (perfil do Brave Origin na RAM)
# - Monta /tmp em tmpfs (RAM, máx. 2 GB) para poupar o SSD Kingston A400
# - Desativa rustdesk.service no boot, rsyslog (duplicado do journald) e kerneloops
# - Configura Cloudflare DNS (1.1.1.1 / 1.0.0.1 + DoT oportunista + Cache)
# - Adiciona vm.compaction_proactiveness = 0 no sysctl
# - Remove 'splash' do GRUB (~2,2 s mais rápido no boot)
# ==============================================================================
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "ERRO: execute com sudo ou pkexec."
  exit 1
fi

BACKUP_DIR="/var/backups/ideapad320-opt"
mkdir -p "$BACKUP_DIR"

echo "======================================================================"
echo " Otimizações Extras - Lenovo Ideapad 320-15IKB"
echo "======================================================================"

echo "==> [1/5] Instalando profile-sync-daemon..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y profile-sync-daemon

echo "==> [2/5] Configurando /tmp na RAM (tmpfs, limite 2 GB)..."
if ! grep -Eq '^[[:space:]]*tmpfs[[:space:]]+/tmp[[:space:]]+tmpfs' /etc/fstab; then
  cp -a /etc/fstab "$BACKUP_DIR/fstab.pre-tmpfs.bak"
  echo "tmpfs /tmp tmpfs defaults,noatime,nosuid,nodev,mode=1777,size=2G 0 0" >> /etc/fstab
  if findmnt --verify --tab-file /etc/fstab >/dev/null 2>&1; then
    echo "    /tmp em tmpfs (2 GB) adicionado ao /etc/fstab e validado!"
  else
    echo "    AVISO: falha ao validar /etc/fstab; restaurando..."
    cp -a "$BACKUP_DIR/fstab.pre-tmpfs.bak" /etc/fstab
  fi
else
  echo "    /tmp em tmpfs já estava configurado."
fi

echo "==> [3/5] Desativando rustdesk.service (início automático), rsyslog e kerneloops..."
systemctl disable --now rustdesk.service 2>/dev/null || true
systemctl disable --now rsyslog.service 2>/dev/null || true
systemctl disable --now syslog.socket 2>/dev/null || true
systemctl disable --now kerneloops.service 2>/dev/null || true

echo "==> [4/5] Configurando Cloudflare DNS (1.1.1.1 / 1.0.0.1 + Cache + DoT oportunista)..."
mkdir -p /etc/systemd/resolved.conf.d
cat > /etc/systemd/resolved.conf.d/10-cloudflare.conf <<'EOF'
[Resolve]
DNS=1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com 2606:4700:4700::1111#cloudflare-dns.com 2606:4700:4700::1001#cloudflare-dns.com
FallbackDNS=1.1.1.1 1.0.0.1
Domains=~.
DNSOverTLS=opportunistic
Cache=yes
EOF
systemctl restart systemd-resolved.service

echo "==> [5/5] Aplicando vm.compaction_proactiveness=0 e removendo 'splash' do GRUB..."
SYSCTL_FILE="/etc/sysctl.d/99-ideapad320-performance.conf"
if ! grep -q "vm.compaction_proactiveness" "$SYSCTL_FILE" 2>/dev/null; then
  cat >> "$SYSCTL_FILE" <<'EOF'

# Evita picos periódicos de compactação de memória em segundo plano no i5-7200U
vm.compaction_proactiveness = 0
EOF
fi
sysctl --system >/dev/null

if grep -Eq '^GRUB_CMDLINE_LINUX_DEFAULT=".*splash.*"' /etc/default/grub; then
  cp -a /etc/default/grub "$BACKUP_DIR/grub.pre-nosplash.bak"
  sed -i -E 's/(^GRUB_CMDLINE_LINUX_DEFAULT="[^"]*)[[:space:]]*\bsplash\b[[:space:]]*([^"]*")/\1 \2/; s/=" +/="/; s/ +"/\"/' /etc/default/grub
  update-grub
  echo "    'splash' removido do GRUB (~2,2 s economizados no boot)."
else
  echo "    'splash' já não estava presente no GRUB."
fi

echo ""
echo "✔ Otimizações extras de sistema aplicadas com sucesso!"
echo "  compaction_proactiveness = $(cat /proc/sys/vm/compaction_proactiveness 2>/dev/null || true)"
grep "^GRUB_CMDLINE_LINUX_DEFAULT=" /etc/default/grub
resolvectl dns | head -n 5 || true
