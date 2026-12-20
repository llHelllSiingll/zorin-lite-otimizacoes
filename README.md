# Otimização Completa + Design Leve — Lenovo Ideapad 320-15IKB (Zorin OS 18.2 Lite)

Conjunto documentado, modular e 100% reversível de scripts, configurações de sistema e personalizações visuais desenvolvidos para extrair o **máximo desempenho real e fluidez visual** de um **Lenovo Ideapad 320-15IKB** rodando **Zorin OS 18.2 Lite (XFCE 4.20 / X11)**.

---

## Hardware e Sistema Alvo

| Componente | Especificação |
| :--- | :--- |
| **Modelo** | Lenovo Ideapad 320-15IKB (`80YH`, BIOS `4WCN47WW`) |
| **Sistema Operacional** | Zorin OS 18.2 Lite (base Ubuntu 24.04 Noble) — Kernel Linux `7.0.0-44-generic` |
| **Ambiente Gráfico** | XFCE 4.20.0 (X11 / `xfwm4` + compositor `picom` v10), tema `ZorinBlue-Light` |
| **Tela** | `1366×768 @ 60 Hz` |
| **Processador** | Intel Core i5-7200U (2 núcleos / 4 threads, 400 MHz – 3,10 GHz) |
| **Memória RAM** | 8 GB (`7,5 GiB` utilizáveis) |
| **Armazenamento** | SSD SATA **Kingston A400 480 GB** (`KINGSTON SA400S37480G`, sem cache DRAM) |
| **GPUs** | Intel HD Graphics 620 (desktop / VA-API) + NVIDIA GeForce 940MX (`nouveau`, suspensa em `auto`) |
| **Navegador** | Brave Origin (`.deb`, rodando em RAM via `profile-sync-daemon`) |

---

## Resultados Medidos (Antes vs. Depois)

| Métrica | Antes | Depois | Ganho |
| :--- | :--- | :--- | :--- |
| **Boot da interface (`graphical.target`)** | `14,62 s` | **`5,38 s`** | **~63% mais rápido (~2,7×)** |
| **Boot total (com firmware + GRUB)** | `27,28 s` | **`18,22 s`** | **~33% mais rápido** |
| **RAM em repouso (sem apps abertos)** | `~2,5 GiB` | **`~1,5 GiB`** | **~1 GB economizado** |
| **Swap / Memória efetiva** | `2 GiB` em disco (SSD) | **`7,5 GiB` ZRAM `zstd`** (prio `100`) + `2 GiB` fallback | **+40% a +60% em multitarefa** |
| **Espaço recuperado no SSD (`fstrim`)** | Não trimado | **201 GiB descartados** (`108,9 GiB` Linux + `92 GiB` Windows) | Menor latência de escrita |
| **Logs em disco (`journald`)** | `96,7 MB` + `rsyslog` duplicado | **`48,6 MB`** (teto de `50 MB`, sem `rsyslog`) | Menos escrita no SSD |
| **Perfil do Brave Origin + `/tmp`** | Gravando no SSD sem DRAM | **100% em RAM (`tmpfs`)** com resync automático | Resposta instantânea |
| **DNS** | Roteador local | **Cloudflare `1.1.1.1` / `1.0.0.1`** (`DNSOverTLS=opportunistic`) | Resolução mais rápida |

---

## Estrutura do Repositório

```text
.
├── README.md
├── docs/
│   ├── 01-OTIMIZACOES-SISTEMA.md      # ZRAM, kernel/sysctl, SSD A400, TLP, DNS, PSD, boot
│   ├── 02-DESIGN-E-LAYOUT.md          # Picom blur, barra superior 26px, dock Mac, janelas e PrtSc
│   └── 03-REVERSAO-E-MANUTENCAO.md    # Backup, reversão por módulo e checagens de saúde
├── configs/
│   ├── system/                        # Configurações aplicadas em /etc e /usr/share
│   └── user/                          # Configurações aplicadas em ~/.config
└── scripts/
    ├── otimizar-sistema.sh            # Otimizações principais de sistema (sudo)
    ├── otimizar-extra.sh              # PSD, /tmp tmpfs, Cloudflare DNS, GRUB sem splash, serviços (sudo)
    ├── otimizar-usuario-xfce.sh       # Ajustes de usuário no XFCE e limpeza de autostart
    ├── organizador-janelas.py         # Daemon GTK/Wnck: abre maximizado e organiza janelas menores
    ├── instalar-picom.sh              # Instala compositor leve picom (sudo)
    ├── alternar-layout-barra.sh       # Alterna entre dock estilo Mac, barra inteira e layout original
    ├── registrar-brave-origin-psd.sh  # Registra Brave Origin no profile-sync-daemon (sudo)
    ├── instalar-cortile.sh            # Alternativa opcional de auto-tiling dinâmico
    └── reverter-otimizacoes.sh        # Reversão completa (--visual | --usuario | --sistema)
```

---

## Documentação Detalhada

1. **[Otimizações de Sistema e Desempenho](docs/01-OTIMIZACOES-SISTEMA.md)** — Memória RAM/ZRAM, tuning do kernel específico para SSD Kingston A400 sem DRAM, proteção anti-travamento (`earlyoom`), energia (`tlp` + `thermald`), Cloudflare DNS, Brave Origin na RAM e redução de boot.
2. **[Design, Layout e Produtividade Leve](docs/02-DESIGN-E-LAYOUT.md)** — Efeito vidro suave com `picom` na Intel HD 620, barra superior fina estilo minimalista, dock inferior flutuante arredondada com auto-ocultação, organizador automático de janelas, miniaturas no `Alt+Tab` e captura livre no `PrtSc`.
3. **[Reversão, Backups e Manutenção](docs/03-REVERSAO-E-MANUTENCAO.md)** — Como desfazer qualquer camada individualmente e comandos rápidos para auditar a saúde do sistema.

---

## Guia Rápido de Aplicação (Reprodução)

> Todos os scripts criam backups automáticos em `/var/backups/ideapad320-opt/` e `~/.local/share/ideapad320-opt-backup/` antes de alterar arquivos críticos.

```bash
# 1. Otimizações principais de sistema (ZRAM, sysctl, SSD, TLP, boot)
sudo ./scripts/otimizar-sistema.sh --tudo --mascarar-gpu-manager

# 2. Otimizações extras (PSD, /tmp em RAM, Cloudflare DNS, serviços e boot sem splash)
sudo ./scripts/otimizar-extra.sh
sudo ./scripts/registrar-brave-origin-psd.sh

# 3. Otimizações de usuário (XFCE, autostart e organizador automático de janelas)
./scripts/otimizar-usuario-xfce.sh
mkdir -p ~/.local/bin
install -m 755 ./scripts/organizador-janelas.py ~/.local/bin/organizador-janelas.py

# 4. Ativar perfil do Brave Origin na RAM (com o navegador fechado)
mkdir -p ~/.config/psd
cp ./configs/user/psd.conf ~/.config/psd/psd.conf
systemctl --user enable --now psd.service

# 5. Design leve: Picom (blur vidro + cantos arredondados) + layout barra dupla estilo Mac
sudo ./scripts/instalar-picom.sh
mkdir -p ~/.config/picom ~/.config/systemd/user ~/.config/gtk-3.0
cp ./configs/user/picom.conf ~/.config/picom/picom.conf
cp ./configs/user/picom.service ~/.config/systemd/user/picom.service
cp ./configs/user/gtk.css ~/.config/gtk-3.0/gtk.css
systemctl --user daemon-reload && systemctl --user enable --now picom.service
./scripts/alternar-layout-barra.sh --dock-mac
```

Reinicie ao final para que `noatime`, `/tmp` em `tmpfs` e o novo tempo de boot entrem em vigor.
