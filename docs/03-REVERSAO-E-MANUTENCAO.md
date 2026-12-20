# 03 — Reversão, Alternância de Layouts e Manutenção

Todas as alterações feitas neste projeto podem ser desfeitas por camada, de forma independente, sem reinstalar o sistema.

---

## 1. Alternar Layout da Barra (Instantâneo)

```bash
# Layout atual: barra superior fina + dock inferior estilo Mac (auto-oculta)
./scripts/alternar-layout-barra.sh --dock-mac

# Mesmo layout, mas mantendo a dock inferior sempre visível
./scripts/alternar-layout-barra.sh --dock-mac-fixa

# Barra superior fina + barra inferior inteira de ponta a ponta centralizada
./scripts/alternar-layout-barra.sh --barra-dupla-inteira

# Restaurar a barra única original (alinhada à esquerda, salva no backup inicial)
./scripts/alternar-layout-barra.sh --original
```

---

## 2. Reverter Otimizações por Camada

```bash
# Reverter APENAS o visual (remove picom, gtk.css, transparência e volta PrtSc/Alt+Tab)
./scripts/reverter-otimizacoes.sh --visual

# Reverter TODOS os ajustes de usuário (inclui visual, organizador de janelas, PSD e autostarts)
./scripts/reverter-otimizacoes.sh --usuario

# Reverter TODOS os ajustes de sistema (ZRAM, sysctl, fstab, GRUB, TLP, DNS e serviços)
sudo ./scripts/reverter-otimizacoes.sh --sistema
```

> **Onde ficam os backups:**
> - Sistema: `/var/backups/ideapad320-opt/` (`fstab.bak`, `grub.bak`, `earlyoom.bak`)
> - Usuário: `~/.local/share/ideapad320-opt-backup/` (`xfwm4-backup.txt`, `xfce4-panel-original.xml`)

---

## 3. Comandos Rápidos de Diagnóstico

```bash
# Tempo de boot detalhado
systemd-analyze && systemd-analyze blame | head -n 10

# Uso de RAM, ZRAM e taxa de compressão
free -h && zramctl && swapon --show

# Conferir perfil do Brave Origin na RAM (profile-sync-daemon)
psd preview

# Conferir Cloudflare DNS ativo
resolvectl status | grep -E "Current DNS|DNSOverTLS"

# Conferir serviços principais
systemctl is-active earlyoom irqbalance tlp thermald fstrim.timer
systemctl --user is-active picom.service psd.service psd-resync.timer

# Conferir montagens SSD (noatime) e /tmp (tmpfs)
df -hT / /tmp && findmnt -no OPTIONS /
```

---

## 4. Observações Futuras Importantes

- **Se instalar o driver proprietário NVIDIA (`nvidia-driver-580` / `470`) no futuro:** desmascare o `gpu-manager.service` antes:
  ```bash
  sudo systemctl unmask gpu-manager.service
  sudo systemctl enable --now gpu-manager.service
  ```
- **Limpeza opcional do Brave antigo:** caso não precise mais dos dados do Brave padrão desinstalado, a pasta legada `~/.config/BraveSoftware/Brave-Browser` (~167 MB) pode ser removida manualmente.
- **Emuladores (`PCSX2` / `DuckStation`):** use `gamemoderun` nas opções de inicialização para prioridade extra de CPU/GPU (o `picom` já se desliga sozinho em tela cheia).
