# 01 — Otimizações de Sistema e Desempenho

Todas as otimizações abaixo foram pensadas especificamente para o conjunto **Intel Core i5-7200U (2C/4T) + 8 GB RAM + SSD SATA Kingston A400 480 GB (sem DRAM) + Intel HD 620 / NVIDIA 940MX** no **Zorin OS 18.2 Lite (Ubuntu 24.04 / Kernel 7.0)**.

---

## 1. Memória RAM e Swap com ZRAM (`zstd`)

- **Pacote:** `systemd-zram-generator`
- **Configuração:** [`configs/system/zram-generator.conf`](../configs/system/zram-generator.conf) → `/etc/systemd/zram-generator.conf`
- **O que faz:** cria `/dev/zram0` com tamanho igual à RAM (`~7,5 GiB` virtuais), compressão **`zstd`** (~2,5× a 3× de taxa de compressão) e **prioridade `100`**.
- **Por quê:** comprimir páginas inativas na própria RAM é ordens de grandeza mais rápido do que gravar swap no SSD SATA, evitando travamentos e poupando ciclos de escrita do Kingston A400. O `/swapfile` de `2 GiB` em disco permanece com prioridade `-1` apenas como reserva de emergência.

---

## 2. Tuning de Kernel (`sysctl`) para ZRAM + SSD sem DRAM

- **Configuração:** [`configs/system/99-ideapad320-performance.conf`](../configs/system/99-ideapad320-performance.conf) → `/etc/sysctl.d/99-ideapad320-performance.conf`
- **Módulo de rede:** [`configs/system/bbr.conf`](../configs/system/bbr.conf) → `/etc/modules-load.d/bbr.conf`

| Parâmetro | Valor | Motivo técnico |
| :--- | :--- | :--- |
| `vm.swappiness` | `130` | Prioriza enviar memória ociosa para o ZRAM rápido, deixando RAM física livre para cache de disco |
| `vm.page-cluster` | `0` | Elimina leitura antecipada (*read-ahead*) de 8 páginas (padrão de HD mecânico), reduzindo latência do ZRAM |
| `vm.vfs_cache_pressure` | `50` | Mantém cache de diretórios e *inodes* na RAM por mais tempo → abertura mais rápida de programas e pastas |
| `vm.dirty_background_bytes` | `33554432` (32 MB) | **Crítico no Kingston A400 sem DRAM:** inicia descarga de escrita cedo, sem acumular rajadas |
| `vm.dirty_bytes` | `134217728` (128 MB) | Impede que grandes buffers de escrita travem a interface quando o SSD esvazia o cache SLC |
| `vm.watermark_boost_factor` | `0` | Evita pausas abruptas de recuperação de memória em desktop interativo |
| `vm.watermark_scale_factor` | `125` | Aciona `kswapd` com margem mais suave antes de estourar a RAM |
| `vm.compaction_proactiveness` | `0` | Evita picos periódicos de CPU em segundo plano no i5-7200U |
| `kernel.nmi_watchdog` | `0` | Reduz interrupções desnecessárias de CPU e economiza bateria |
| `net.core.default_qdisc` | `fq_codel` | Menor latência de rede sob carga (*bufferbloat*) |
| `net.ipv4.tcp_congestion_control` | `bbr` | Controle de congestionamento moderno da Google para conexões mais estáveis |
| `net.ipv4.tcp_fastopen` | `3` | Acelera abertura de conexões TCP |

> **Por que `preload` não foi instalado:** em SSDs, o `preload` consome RAM e I/O no boot sem entregar ganho real. O ganho de abertura vem de `vfs_cache_pressure=50`, `noatime` e ZRAM.

---

## 3. Proteção Anti-Travamento (`earlyoom`) e `irqbalance`

- **Configuração:** [`configs/system/earlyoom`](../configs/system/earlyoom) → `/etc/default/earlyoom`
- **Função do `earlyoom`:** monitora RAM e swap continuamente e encerra apenas o processo vilão (ex.: aba travada de navegador) quando resta `<5%` de RAM e `<10%` de swap — **antes** que o sistema congele. Processos essenciais (`systemd`, `Xorg`, `xfwm4`, `xfce4-session`, `xfce4-panel`, `lightdm`) estão protegidos com `--avoid`.
- **Função do `irqbalance`:** distribui interrupções de hardware equilibradamente entre os 4 threads do i5-7200U.

---

## 4. Otimizações do SSD Kingston A400 e RAMFS

- **`noatime` em `/` (`/etc/fstab`):** elimina gravações de carimbo de leitura toda vez que um arquivo é acessado.
- **Escalonador de I/O `none`:** [`configs/system/60-ssd-scheduler.rules`](../configs/system/60-ssd-scheduler.rules) → `/etc/udev/rules.d/60-ssd-scheduler.rules` reduz latência em SSDs (`rotational==0`).
- **TRIM ativo (`fstrim.timer`):** executado imediatamente (`108,9 GiB` liberados em `/` e `92 GiB` na partição Windows) e mantido semanalmente.
- **`/tmp` em `tmpfs` (limite `2G`):** adicionado ao `/etc/fstab` (`tmpfs /tmp tmpfs defaults,noatime,nosuid,nodev,mode=1777,size=2G 0 0`), acelerando arquivos temporários e poupando escrita no SSD.
- **Limite de logs do `journald`:** [`configs/system/50-size.conf`](../configs/system/50-size.conf) → `/etc/systemd/journald.conf.d/50-size.conf` (`SystemMaxUse=50M`, `RuntimeMaxUse=20M`), reduzindo logs de `96,7 MB` para `48,6 MB`.

---

## 5. Brave Origin Rodando em RAM (`profile-sync-daemon`)

- **Pacote:** `profile-sync-daemon` (`psd`)
- **Definição customizada do navegador:** [`configs/system/brave-origin.psd`](../configs/system/brave-origin.psd) → `/usr/share/psd/browsers/brave-origin`
- **Configuração de usuário:** [`configs/user/psd.conf`](../configs/user/psd.conf) → `~/.config/psd/psd.conf` (`USE_BACKUPS="yes"`, `BACKUP_LIMIT=3`)
- **Serviços ativos:** `psd.service` e `psd-resync.timer` (`systemd --user`)
- **Resultado:** todo o perfil do **Brave Origin** (`~154 MB` em `~/.config/BraveSoftware/Brave-Origin`) roda diretamente na RAM (`/run/user/1000/psd/carvalho-brave-origin`) com sincronização periódica e segura no desligamento, eliminando engasgos de SQLite no SSD sem DRAM.

---

## 6. CPU, Energia, GPU e Aceleração de Vídeo

- **TLP + `thermald`:** [`configs/system/01-ideapad320.conf`](../configs/system/01-ideapad320.conf) → `/etc/tlp.d/01-ideapad320.conf`
  - Na tomada (`AC`): governor `performance` e EPP `performance`, áudio e Wi-Fi sem economia agressiva.
  - Na bateria (`BAT`): governor `powersave` e EPP `balance_performance` com Turbo Boost dinâmico habilitado.
  - GPU dedicada NVIDIA 940MX mantida suspensa (`RUNTIME_PM=auto`) quando ociosa.
  - `thermald` mantido ativo para proteção térmica contínua.
- **Vídeo por hardware (Intel HD 620):** instalado `intel-media-va-driver-non-free` para melhor decodificação VA-API em vídeos (menos carga na CPU).
- **Emuladores (`PCSX2`, `DuckStation`):** `gamemode` já instalado no sistema (pode ser usado com `gamemoderun`).

---

## 7. DNS Rápido (Cloudflare DNS)

- **Configuração:** [`configs/system/10-cloudflare.conf`](../configs/system/10-cloudflare.conf) → `/etc/systemd/resolved.conf.d/10-cloudflare.conf`
- **Servidores:** `1.1.1.1` / `1.0.0.1` e IPv6 `2606:4700:4700::1111` / `2606:4700:4700::1001` com `Domains=~.`, `Cache=yes` e `DNSOverTLS=opportunistic` (criptografado sempre que suportado pela rede, sem quebrar portais cativos).

---

## 8. Aceleração de Boot e Limpeza de Segundo Plano

| Ação | Motivo / Ganho |
| :--- | :--- |
| Mascarado `gpu-manager.service` | Economizou **~11,3 s** no boot (seguro usando Intel + `nouveau`; desmascarar caso instale driver proprietário NVIDIA) |
| Mascarado `NetworkManager-wait-online.service` | Economizou **~5,6 s** no boot |
| Removido `splash` e reduzido `GRUB_TIMEOUT` para `2 s` | Economizou **~2,2 s** no `plymouth-quit-wait` + espera do menu (mantendo dual-boot Windows) |
| Desativado `ModemManager.service` | Modem celular 3G/4G inexistente no hardware |
| Desativado `rustdesk.service` no boot | Liberou **~130 MB** de RAM e CPU contínua (o usuário abre o RustDesk manualmente quando precisa) |
| Desativados `rsyslog.service` e `kerneloops.service` | Eliminou duplicação de logs em disco já cobertos pelo `systemd-journald` |
| Silenciadas atualizações em 2º plano da Loja (`gnome-software`) | Evitou picos de **~550–670 MB** de RAM e ~25% CPU em segundo plano (`gsettings` `download-updates=false`, `allow-updates=false`), mantendo a Loja 100% funcional ao abrir |
| Limpeza de 7 itens inúteis no autostart da sessão | `spice-vdagent`, `org.gnome.Software`, `ubuntu-advantage-notification`, `geoclue`, `onboard`, `orca` desativados via `~/.config/autostart/` |

**Resultado no boot da interface gráfica (`graphical.target`):** caiu de **`14,62 s`** para **`5,38 s`**.
