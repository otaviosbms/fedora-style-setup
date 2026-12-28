#!/usr/bin/env bash
###############################################################################
# gnome-style-setup.sh (v4 - soft)
#
# Aplica só as mudanças mais importantes de um visual estilo macOS no GNOME
# do Fedora, sem mexer em tema GTK, cursor, fontes ou configurações do
# terminal:
#   - Atualização do sistema (dnf upgrade)
#   - Dock estilo macOS (Dash to Dock): inferior, flutuante, sempre visível e com
#     um ponto nos apps abertos; o clique no ícone do app minimiza/restaura a
#     janela (como no Ubuntu)
#   - Ícones na área de trabalho (Desktop Icons NG - DING)
#   - Pastas na cor de destaque do sistema (Adwaita Colors + serviço do usuário
#     que acompanha a troca de cor)
#   - Botões de minimizar/maximizar na barra de título (como no Ubuntu)
#   - Desativação do hot corner (canto superior esquerdo abrindo Activities)
#   - Blur no painel e no dock (Blur My Shell)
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
# Liga ou desliga uma extensão escrevendo direto nas listas do GNOME Shell.
# "gnome-extensions enable" falha para extensão recém-instalada, que o Shell só
# carrega no próximo login; a lista já fica valendo para esse login.
# Uso: set_extension <uuid> on|off
# -----------------------------------------------------------------------------
set_extension() {
  python3 - "$1" "$2" <<'PY'
import ast, subprocess, sys

uuid, state = sys.argv[1], sys.argv[2]

def update(key, present):
    out = subprocess.check_output(
        ["gsettings", "get", "org.gnome.shell", key], text=True).strip()
    items = ast.literal_eval(out.removeprefix("@as "))
    if (uuid in items) == present:
        return
    items = items + [uuid] if present else [i for i in items if i != uuid]
    subprocess.run(
        ["gsettings", "set", "org.gnome.shell", key, str(items)], check=True)

if state == "on":
    update("disabled-extensions", False)
update("enabled-extensions", state == "on")
PY
}

# -----------------------------------------------------------------------------
# Desinstalação: desfaz tudo que este script aplica (não remove os pacotes
# dnf, só desabilita extensões e reseta os gsettings/arquivos que este
# script criou).
# -----------------------------------------------------------------------------
uninstall() {
  log "Desabilitando extensões"
  set_extension dash-to-dock@micxgx.gmail.com off
  set_extension blur-my-shell@aunetx off
  set_extension ding@rastersoft.com off

  log "Removendo a extensão de ícones da área de trabalho (DING)"
  rm -rf "$HOME/.local/share/gnome-shell/extensions/ding@rastersoft.com"

  log "Removendo os ícones na cor de destaque"
  systemctl --user disable --now gnome-accent-icons.service || true
  rm -f "$HOME/.config/systemd/user/gnome-accent-icons.service" "$HOME/.local/bin/gnome-accent-icons"
  systemctl --user daemon-reload || true
  gsettings reset org.gnome.desktop.interface icon-theme
  rm -rf "$HOME/.local/share/icons/Adwaita-"{blue,teal,brown,green,orange,pink,purple,red,slate,yellow}

  log "Restaurando os botões de janela ao padrão do GNOME"
  gsettings reset org.gnome.desktop.wm.preferences button-layout

  log "Restaurando o hot corner"
  gsettings reset org.gnome.desktop.interface enable-hot-corners

  log "Restaurando configurações do dock e do blur"
  gsettings reset-recursively org.gnome.shell.extensions.dash-to-dock || true
  gsettings reset org.gnome.shell.extensions.blur-my-shell.panel blur || true
  gsettings reset org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur || true
  gsettings reset org.gnome.shell.extensions.blur-my-shell.dash-to-dock static-blur || true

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
  gnome-extensions-app \
  gnome-shell-extension-dash-to-dock \
  gnome-shell-extension-blur-my-shell \
  git \
  meson ninja-build gettext \
  gtk-update-icon-cache

log "Habilitando extensões"
set_extension dash-to-dock@micxgx.gmail.com on
set_extension blur-my-shell@aunetx on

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
set_extension ding@rastersoft.com on

log "Configurando os ícones da área de trabalho (DING)"
gsettings set org.gnome.shell.extensions.ding icon-size 'small'
gsettings set org.gnome.shell.extensions.ding arrangeorder 'NAME'
gsettings set org.gnome.shell.extensions.ding start-corner 'top-left'
gsettings set org.gnome.shell.extensions.ding show-trash false
gsettings set org.gnome.shell.extensions.ding show-home true
gsettings set org.gnome.shell.extensions.ding show-volumes true

# -----------------------------------------------------------------------------
# 2.1. Pastas na cor de destaque do sistema
# -----------------------------------------------------------------------------
# A DING usa o tema de ícones do sistema, mas as pastas do Adwaita são sempre
# azuis. O Adwaita Colors gera uma variante do tema por cor (Adwaita-orange,
# Adwaita-green...) em ~/.local/share/icons, e o serviço abaixo troca de
# variante quando a cor de destaque muda.
#
# ATENÇÃO: o "setup" é código de terceiros baixado em tempo de execução e roda
# com as permissões do seu usuário (não root). Para auditar antes, o arquivo
# fica em "$WORKDIR/Adwaita-colors/setup".
log "Instalando os ícones na cor de destaque (Adwaita Colors)"
cd "$WORKDIR"
if [ ! -d Adwaita-colors ]; then
  git clone --depth=1 https://github.com/dpejoh/Adwaita-colors.git
else
  (cd Adwaita-colors && git pull --ff-only)
fi
bash Adwaita-colors/setup -i
cd "$HOME"

mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user"

cat > "$HOME/.local/bin/gnome-accent-icons" <<'EOF'
#!/usr/bin/env bash
# Mantém o tema de ícones na mesma cor de destaque do GNOME. Se você escolher
# um tema de ícones que não seja Adwaita, ele não é alterado.
apply() {
  case "$(gsettings get org.gnome.desktop.interface icon-theme)" in
    "'Adwaita'" | "'Adwaita-"*) ;;
    *) return ;;
  esac
  color="$(gsettings get org.gnome.desktop.interface accent-color | tr -d "'")"
  if [ -d "$HOME/.local/share/icons/Adwaita-$color" ]; then
    gsettings set org.gnome.desktop.interface icon-theme "Adwaita-$color"
  fi
}

apply
gsettings monitor org.gnome.desktop.interface accent-color | while read -r _; do
  apply
done
EOF
chmod +x "$HOME/.local/bin/gnome-accent-icons"

cat > "$HOME/.config/systemd/user/gnome-accent-icons.service" <<'EOF'
[Unit]
Description=Ícones na cor de destaque do GNOME
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart=%h/.local/bin/gnome-accent-icons
Restart=on-failure

[Install]
WantedBy=graphical-session.target
EOF

systemctl --user daemon-reload
systemctl --user enable gnome-accent-icons.service
systemctl --user restart gnome-accent-icons.service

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
# Aparência: um único ponto por app aberto. O fundo do dock fica por conta do
# Blur My Shell (seção 5).
gsettings set org.gnome.shell.extensions.dash-to-dock running-indicator-style 'DOT'
# Comportamento
gsettings set org.gnome.shell.extensions.dash-to-dock click-action 'minimize'
gsettings set org.gnome.shell.extensions.dash-to-dock scroll-switch-workspace false
gsettings set org.gnome.shell.extensions.dash-to-dock disable-overview-on-startup true

# -----------------------------------------------------------------------------
# 5. Blur no painel e no dock (Blur My Shell)
# -----------------------------------------------------------------------------
# O fundo do dock vem só do Blur My Shell: o script não configura a
# transparência do Dash to Dock. Ainda não testado nesta versão; se aparecerem
# cantos desencontrados, mude a linha do dash-to-dock abaixo para false.
log "Ativando efeito de blur (painel e dock)"
gsettings set org.gnome.shell.extensions.blur-my-shell.panel blur true
gsettings set org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur true
# Blur dinâmico: desfoca o que está atrás do dock, inclusive janelas. O padrão
# da extensão (estático) desfoca só o papel de parede.
gsettings set org.gnome.shell.extensions.blur-my-shell.dash-to-dock static-blur false

# -----------------------------------------------------------------------------
# 6. Wallpaper (opcional) — descomente e ajuste o caminho se quiser definir já
# -----------------------------------------------------------------------------
# gsettings set org.gnome.desktop.background picture-uri "file:///caminho/para/wallpaper.jpg"
# gsettings set org.gnome.desktop.background picture-uri-dark "file:///caminho/para/wallpaper.jpg"

log "Concluído! Faça LOGOUT/LOGIN (não só reiniciar o Shell) para tudo aplicar."
