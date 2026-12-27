#!/usr/bin/env bash
###############################################################################
# gnome-style-setup.sh (v4 - soft)
#
# Aplica só as mudanças mais importantes de um visual estilo macOS no GNOME
# do Fedora, sem mexer em tema GTK, ícones de app,
# cursor, fontes ou configurações do terminal:
#   - Atualização do sistema (dnf upgrade)
#   - Dock estilo macOS (Dash to Dock): inferior, flutuante, sempre visível e com
#     um ponto nos apps abertos; o clique no ícone do app minimiza/restaura a
#     janela (como no Ubuntu)
#   - Ícones na área de trabalho (Desktop Icons NG - DING)
#   - Botões de minimizar/maximizar na barra de título (como no Ubuntu)
#   - Desativação do hot corner (canto superior esquerdo abrindo Activities)
#   - Blur no painel (Blur My Shell); o dock usa só a transparência nativa
#     do Dash to Dock, sem blur (ver comentário na seção 5 do porquê)
#
# Uso:
#   chmod +x gnome-style-setup.sh
#   ./gnome-style-setup.sh              # instala e aplica
#   ./gnome-style-setup.sh --uninstall  # desfaz as configurações aplicadas
#
# IMPORTANTE: depois de rodar, faça LOGOUT/LOGIN completo (não basta
# "Alt+F2 r", isso só existe no X11 e a maioria das instalações Fedora
# hoje roda em Wayland). O GNOME só carrega as extensões novas numa
# sessão de shell nova.
#
# COMPATIBILIDADE (checada em dez/2026, pelos pacotes e metadados publicados;
# esta versão do script ainda não foi testada num Fedora 45 real):
#   - Fedora 45 (GNOME Shell 51.x): Dash to Dock (110) e Blur My Shell (78)
#     estão nos repositórios oficiais do Fedora.
#   - Desktop Icons NG (DING) não tem pacote no repositório do Fedora, então
#     este script compila e instala a extensão a partir do código-fonte
#     oficial (branch master, que declara suporte a GNOME 50 e 51).
#   - Desde o GNOME 50, o gerenciamento de extensões saiu do GNOME Tweaks: ao
#     abrir o Tweaks pela primeira vez você verá um aviso "Extensions Has
#     Moved". Isso é esperado, não é erro do script. Este script já
#     habilita as extensões via linha de comando (gnome-extensions), sem
#     depender da interface do Tweaks.
###############################################################################

set -euo pipefail

log() { echo -e "\n\033[1;36m==> $1\033[0m"; }

if [ "$(id -u)" -eq 0 ]; then
  echo "Não execute este script como root. Rode como usuário normal (ele usa sudo quando precisa)."
  exit 1
fi

if [[ "${XDG_CURRENT_DESKTOP:-}" != *GNOME* ]]; then
  echo "Este script configura gsettings e extensões do GNOME Shell."
  echo "Sessão atual: '${XDG_CURRENT_DESKTOP:-desconhecida}' (esperado: algo com 'GNOME')."
  echo "Rode numa sessão GNOME (Fedora Workstation) para evitar configurar o desktop errado."
  exit 1
fi

# -----------------------------------------------------------------------------
# Desinstalação: desfaz tudo que este script aplica (não remove os pacotes
# dnf, só desabilita extensões e reseta os gsettings/arquivos que este
# script criou).
# -----------------------------------------------------------------------------
uninstall() {
  log "Desabilitando extensões"
  gnome-extensions disable dash-to-dock@micxgx.gmail.com || true
  gnome-extensions disable blur-my-shell@aunetx || true
  gnome-extensions disable ding@rastersoft.com || true

  log "Removendo a extensão de ícones da área de trabalho (DING)"
  rm -rf "$HOME/.local/share/gnome-shell/extensions/ding@rastersoft.com"

  log "Restaurando os botões de janela ao padrão do GNOME"
  gsettings reset org.gnome.desktop.wm.preferences button-layout

  log "Restaurando o hot corner"
  gsettings reset org.gnome.desktop.interface enable-hot-corners

  log "Restaurando configurações do dock e do blur"
  gsettings reset-recursively org.gnome.shell.extensions.dash-to-dock || true
  gsettings reset org.gnome.shell.extensions.blur-my-shell.panel blur || true
  gsettings reset org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur || true

  log "Concluído! Faça LOGOUT/LOGIN para tudo voltar ao padrão."
}

case "${1:-}" in
  --uninstall)
    uninstall
    exit 0
    ;;
  "") ;;
  *)
    echo "Uso: $0 [--uninstall]"
    exit 1
    ;;
esac

# -----------------------------------------------------------------------------
# 0. Atualização padrão do sistema (Fedora)
# -----------------------------------------------------------------------------
log "Atualizando o sistema (dnf upgrade)"
sudo dnf upgrade --refresh -y

# -----------------------------------------------------------------------------
# 1. Dependências e extensões via dnf
# -----------------------------------------------------------------------------
# Por que via dnf e não via extensions.gnome.org / gnome-shell-extension-installer:
# extensões instaladas "soltas" em ~/.local/share/gnome-shell/extensions/ não
# registram o schema do gsettings no sistema, então comandos como
# `gsettings set org.gnome.shell.extensions.dash-to-dock ...` costumam falhar
# com "No such schema". Instalando via dnf, o pacote RPM registra o schema em
# /usr/share/glib-2.0/schemas e o gsettings funciona de verdade.
log "Instalando dependências e extensões (via pacotes oficiais do Fedora)"
sudo dnf install -y \
  gnome-tweaks \
  gnome-extensions-app \
  dconf-editor \
  gnome-shell-extension-dash-to-dock \
  gnome-shell-extension-blur-my-shell \
  git \
  meson ninja-build gettext

log "Habilitando extensões"
gnome-extensions enable dash-to-dock@micxgx.gmail.com || true
gnome-extensions enable blur-my-shell@aunetx || true
echo "Se algum 'enable' acima falhar, é normal em sessão recém-instalada:"
echo "faça logout/login e rode de novo só a parte de 'enable' + gsettings."

# -----------------------------------------------------------------------------
# 2. Ícones na área de trabalho (Desktop Icons NG - DING)
# -----------------------------------------------------------------------------
# Sem pacote no Fedora, então compila a partir do código-fonte oficial. O
# próprio script local_install.sh do projeto cuida do build (meson/ninja) e
# da instalação em ~/.local/share/gnome-shell/extensions/.
log "Instalando extensão de ícones na área de trabalho (DING)"
WORKDIR="$HOME/.cache/gnome-style-setup"
mkdir -p "$WORKDIR" && cd "$WORKDIR"

if [ ! -d desktop-icons-ng ]; then
  git clone --depth=1 https://gitlab.com/rastersoft/desktop-icons-ng.git
else
  (cd desktop-icons-ng && git pull --ff-only)
fi

# ATENÇÃO: a linha abaixo executa o instalador oficial do projeto
# (local_install.sh) com as permissões do seu usuário (não root). É código
# de terceiros baixado em tempo de execução — se quiser auditar antes,
# o arquivo fica em "$WORKDIR/desktop-icons-ng/local_install.sh".
(cd desktop-icons-ng && ./local_install.sh)

cd "$HOME"
gnome-extensions enable ding@rastersoft.com || true

log "Configurando os ícones da área de trabalho (DING)"
gsettings set org.gnome.shell.extensions.ding icon-size 'small'
gsettings set org.gnome.shell.extensions.ding arrangeorder 'NAME'
gsettings set org.gnome.shell.extensions.ding start-corner 'top-left'
gsettings set org.gnome.shell.extensions.ding show-trash false
gsettings set org.gnome.shell.extensions.ding show-home true
gsettings set org.gnome.shell.extensions.ding show-volumes true

# -----------------------------------------------------------------------------
# 3. Botões de minimizar/maximizar na janela, estilo Ubuntu
# -----------------------------------------------------------------------------
log "Adicionando botões de minimizar/maximizar na barra de título"
gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close'

# -----------------------------------------------------------------------------
# 3.1. Desativar o "hot corner" (canto superior esquerdo abre a Activities)
# -----------------------------------------------------------------------------
log "Desativando o hot corner do canto superior esquerdo"
gsettings set org.gnome.desktop.interface enable-hot-corners false

# -----------------------------------------------------------------------------
# 4. Dock estilo macOS (Dash to Dock)
# -----------------------------------------------------------------------------
# O mais próximo possível do Dock do macOS com o que o Dash to Dock oferece.
# Não há ampliação dos ícones ao passar o mouse: a extensão não tem essa opção.
log "Configurando o dock"
# Posição e tamanho: embaixo, centralizado e flutuante, só da largura dos ícones
gsettings set org.gnome.shell.extensions.dash-to-dock dock-position 'BOTTOM'
gsettings set org.gnome.shell.extensions.dash-to-dock extend-height false
gsettings set org.gnome.shell.extensions.dash-to-dock height-fraction 0.9
gsettings set org.gnome.shell.extensions.dash-to-dock dash-max-icon-size 48
gsettings set org.gnome.shell.extensions.dash-to-dock icon-size-fixed false
# Sempre visível, como o padrão do macOS. Com dock-fixed true, as opções de
# autohide/intellihide são ignoradas.
gsettings set org.gnome.shell.extensions.dash-to-dock dock-fixed true
# Itens: botão de apps à esquerda (como o Launchpad) e lixeira na outra ponta.
# Os discos já aparecem na área de trabalho (DING), então saem do dock.
gsettings set org.gnome.shell.extensions.dash-to-dock show-apps-at-top true
gsettings set org.gnome.shell.extensions.dash-to-dock show-trash true
gsettings set org.gnome.shell.extensions.dash-to-dock show-mounts false
# Aparência: um único ponto por app aberto e fundo translúcido
gsettings set org.gnome.shell.extensions.dash-to-dock running-indicator-style 'DOT'
gsettings set org.gnome.shell.extensions.dash-to-dock transparency-mode 'FIXED'
gsettings set org.gnome.shell.extensions.dash-to-dock background-opacity 0.5
# Comportamento
gsettings set org.gnome.shell.extensions.dash-to-dock click-action 'minimize'
gsettings set org.gnome.shell.extensions.dash-to-dock scroll-switch-workspace false
gsettings set org.gnome.shell.extensions.dash-to-dock disable-overview-on-startup true

# -----------------------------------------------------------------------------
# 5. Blur no painel (Blur My Shell)
# -----------------------------------------------------------------------------
# O blur no dock foi desativado de propósito: o módulo dash-to-dock do
# Blur My Shell disputa o mesmo fundo com o Dash to Dock (que já desenha seu
# próprio fundo via transparency-mode/background-opacity), causando cantos
# desencontrados e um visual quadrado/sem transparência agradável. Preferimos
# a transparência nativa do Dash to Dock (item 4) para o dock.
log "Ativando efeito de blur (apenas no painel)"
gsettings set org.gnome.shell.extensions.blur-my-shell.panel blur true
gsettings set org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur false

# -----------------------------------------------------------------------------
# 6. Wallpaper (opcional) — descomente e ajuste o caminho se quiser definir já
# -----------------------------------------------------------------------------
# gsettings set org.gnome.desktop.background picture-uri "file:///caminho/para/wallpaper.jpg"
# gsettings set org.gnome.desktop.background picture-uri-dark "file:///caminho/para/wallpaper.jpg"

log "Concluído! Faça LOGOUT/LOGIN (não só reiniciar o Shell) para tudo aplicar."
