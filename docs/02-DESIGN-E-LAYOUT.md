# 02 — Design, Layout e Produtividade Leve

Todas as personalizações visuais foram projetadas para entregar um **visual moderno estilo vidro suave + produtividade imediata**, usando aceleração OpenGL nativa da **Intel HD Graphics 620** sem sacrificar o ganho de desempenho.

---

## 1. Compositor Leve com Blur Vidro (`picom` v10)

- **Configuração:** [`configs/user/picom.conf`](../configs/user/picom.conf) → `~/.config/picom/picom.conf`
- **Serviço persistente:** [`configs/user/picom.service`](../configs/user/picom.service) → `~/.config/systemd/user/picom.service` (`Restart=on-failure`, `StartLimitIntervalSec=0`)
- **Compositor interno do `xfwm4`:** desativado (`/general/use_compositing = false`) para evitar conflito.

### Principais escolhas técnicas
- **Motor:** `backend = "glx"`, `vsync = true`, `use-damage = true` (redesenha apenas regiões alteradas da tela).
- **Jogos/Emuladores sem perda de FPS:** `unredir-if-possible = true` desativa o compositor automaticamente em aplicativos em tela cheia.
- **Blur `dual_kawase` (`strength = 4`):** deixa o tema claro **`ZorinBlue-Light`** com efeito vidro fosco confortável para os olhos (sem precisar ir para o modo escuro).
- **Cantos arredondados seletivos (`corner-radius = 14`):** aplicados na **dock inferior** e em **janelas flutuantes/menores**, excluídos automaticamente da barra superior (`class_g = 'Xfce4-panel' && y = 0`), janelas maximizadas, tela cheia e seletor de captura (`xfce4-screenshooter`).
- **Transições instantâneas:** `fade-delta = 4` (`step = 0.09`), mantendo resposta visual seca e rápida.

---

## 2. Layout Duplo de Barras (`xfce4-panel` nativo — 0 MB extra)

Gerenciado pelo script [`scripts/alternar-layout-barra.sh`](../scripts/alternar-layout-barra.sh) com backup completo do painel original em `~/.local/share/ideapad320-opt-backup/xfce4-panel-original.xml`.

### Barra Superior Fina (`panel-1`, `26 px`, ponta a ponta, vidro claro `78%`)
- **Esquerda:**
  1. **Botão Desligar (`⏻`)** — [`configs/user/desligar.desktop`](../configs/user/desligar.desktop) (`system-shutdown-symbolic`, abre o menu nativo `xfce4-session-logout` com Desligar / Reiniciar / Suspender / Sair).
  2. **Data / Calendário** — `plugin-16` (`%a, %d %b`, abre o calendário alinhado à esquerda ao clicar).
  3. **Notificações (`🔔`)** — `plugin-6` (`notification-plugin`).
- **Centro (100% balanceado):**
  - **Relógio puro** — `plugin-10` (`%R`, sem data).
- **Direita:**
  - Bandeja de aplicativos (`systray` — Wi-Fi, Bluetooth, apps minimizados), `indicator`, Som (`pulseaudio`) e Bateria/Energia (`power-manager-plugin`).

### Dock Inferior Flutuante Estilo Mac (`panel-0`, `48 px`, vidro claro `80%`)
- **Conteúdo unificado:** **Menu Zorin (`plugin-1`) + Ícones `docklike` (`plugin-3`)** juntos em uma peça única arredondada (sem separador criando fenda).
- **Acabamento CSS:** [`configs/user/gtk.css`](../configs/user/gtk.css) → `~/.config/gtk-3.0/gtk.css` remove os fundos brancos quadrados herdados do tema `ZorinBlue-Light` nos botões da barra, deixando o fundo de vidro homogêneo e botões arredondados ao passar o mouse.
- **Flutuação sobre aplicativos (`enable-struts = false`):** janelas maximizadas aproveitam **100% da tela até embaixo**, sem faixas vazias nos cantos.
- **Auto-ocultação limpa (`autohide-behavior = 2` + `popdown-speed = 0`):** esconde automaticamente quando o mouse sai de cima e surge ao tocar a borda inferior. O parâmetro `popdown-speed = 0` corrige o bug clássico do `xfce4-panel` onde a animação de recolhimento fazia a dock aparecer no canto `(0, 0)` atrás da barra superior.

### Terminal Translúcido
- `xfce4-terminal` configurado com `background-mode = TERMINAL_BACKGROUND_TRANSPARENT` e `background-darkness = 0.86`, ganhando efeito vidro escuro com o blur do `picom`.

---

## 3. Organização Automática de Janelas

- **Script:** [`scripts/organizador-janelas.py`](../scripts/organizador-janelas.py) → instalado em `~/.local/bin/organizador-janelas.py` com autostart em `~/.config/autostart/organizador-janelas.desktop`.
- **Tecnologia:** Python + `GTK 3` / `libwnck` orientado a eventos (0,0% CPU parado, ~40 MB RSS com bibliotecas GTK compartilhadas).
- **Comportamento configurado:**
  1. **Abertura padrão maximizada:** qualquer janela normal de aplicativo abre automaticamente maximizada (ignorando diálogos de senha, popups, calculadoras, notificações e janelas utilitárias).
  2. **Reorganização automática lado a lado:** ao desmaximizar 2 ou mais janelas na mesma área de trabalho, elas se alinham automaticamente (50%/50% para 2 janelas; grade limpa para 3–4), respeitando a área útil das barras e aguardando caso o botão do mouse esteja pressionado durante um arraste.
  3. **Encaixe nas bordas igual ao Windows:** `xfwm4` ajustado com `tile_on_move=true`, `snap_to_border=true`, `snap_to_windows=true` e **`wrap_windows=false`** (impede que arrastar para a lateral jogue a janela para outro workspace em vez de dividir 50%/50%). Atalhos `Super + Setas` mantidos ativos.

---

## 4. Miniaturas e Captura de Tela (`PrtSc`)

- **Miniaturas na barra de tarefas:** `showPreviews=true` ativo no `xfce4-docklike-plugin` (`~/.config/xfce4/panel/docklike-3.rc`).
- **Miniaturas no `Alt+Tab`:** `/general/cycle_preview = true` no `xfwm4` (0 MB extra).
- **Atalhos de captura (`xfce4-screenshooter` nativo):**
  - `PrtSc` → recorte livre imediato (`xfce4-screenshooter -r`)
  - `Shift + PrtSc` → tela inteira (`xfce4-screenshooter -f`)
  - `Alt + PrtSc` → janela ativa (`xfce4-screenshooter -w`)
