# gnome-style-setup.sh

Script bash para aplicar um visual **soft** estilo macOS no GNOME do Fedora,
com só as mudanças mais importantes: dock, ícones na área de trabalho,
botões de janela e um leve blur. Sem trocar tema GTK, cursor, fontes ou
configurações do terminal.

## O que o script faz

- Atualiza o sistema (`dnf upgrade --refresh`)
- Habilita as extensões escrevendo direto na lista do GNOME Shell, para já
  valerem no próximo login, sem precisar rodar o script de novo
- Configura o **Dash to Dock** para se parecer com o Dock do macOS: embaixo,
  centralizado e flutuante, sempre visível, ícones de até 48 px, botão de apps à
  esquerda, lixeira na outra ponta (sem os discos, que ficam na área de
  trabalho), um único ponto nos apps abertos. A rolagem
  sobre o dock não troca de área de trabalho, e a sessão abre direto na área de
  trabalho, sem a visão de Activities. Clicar no ícone de um app aberto
  minimiza/restaura a janela (como no Ubuntu). Não há a ampliação dos ícones
  ao passar o mouse, que o Dash to Dock não oferece
- Instala e habilita **ícones na área de trabalho** (Desktop Icons NG - DING)
- Faz as **pastas seguirem a cor de destaque** do sistema: instala o Adwaita
  Colors e um serviço do usuário (`gnome-accent-icons`) que troca o tema de
  ícones quando a cor muda. Além das pastas, o tema recolore alguns ícones de
  apps e de tipos de arquivo. Se você escolher um tema de ícones que não seja
  Adwaita, o serviço não mexe nele
- Adiciona os botões de **minimizar/maximizar** na barra de título das janelas
  (como no Ubuntu; o Fedora por padrão só mostra o botão de fechar)
- Desativa o **hot corner** (mover o cursor pro canto superior esquerdo não
  abre mais a lista de apps/Activities)
- Ativa um leve efeito de **blur no painel e no dock** com o **Blur My Shell**. A
  transparência própria do Dash to Dock não é configurada. No dock o blur é
  dinâmico, ou seja, também desfoca as janelas que passam atrás dele

## Compatibilidade

Voltado para:

- **Fedora Linux 45**
- **GNOME Shell 51.x**

A compatibilidade foi conferida em dez/2026 pelos pacotes e metadados
publicados; esta versão do script ainda **não foi testada** num Fedora 45
real. Há um relato de que o Dash to Dock 110 faz o dock aparecer e sumir no
GNOME 51 ([issue #2751](https://github.com/micheleg/dash-to-dock/issues/2751),
fechada sem versão de correção indicada).

As extensões Dash to Dock e Blur My Shell são instaladas via `dnf`, usando
os pacotes oficiais do repositório do Fedora — isso evita o erro comum de
"No such schema" que acontece quando extensões são instaladas soltas fora
do gerenciador de pacotes.

A extensão de ícones na área de trabalho (DING) não tem pacote no Fedora,
então o script a compila a partir do código-fonte oficial (branch master,
que declara suporte a GNOME 50 e 51).

## Requisitos

- Fedora Linux com GNOME Shell (Workstation), numa **sessão GNOME já
  logada** — o script confere `$XDG_CURRENT_DESKTOP` e recusa rodar fora
  dela
- Usuário com permissão de `sudo`
- Conexão com a internet (para o `dnf`, para baixar a extensão DING do
  GitLab e o Adwaita Colors do GitHub)

## Como usar

```bash
chmod +x gnome-style-setup.sh
./gnome-style-setup.sh              # instala e aplica
./gnome-style-setup.sh --uninstall  # desfaz as configurações aplicadas
```

Depois que o script terminar, **faça logout e login novamente** (não use
apenas "Alt+F2 r" — esse atalho só funciona no X11, e a maioria das
instalações atuais do Fedora roda em Wayland). O GNOME só carrega as
extensões novas em uma sessão de shell nova.

> A extensão DING é instalada rodando o `local_install.sh` oficial do
> projeto (código de terceiros, baixado do GitLab em tempo de execução,
> com as permissões do seu usuário — nunca root). Se quiser auditar antes
> de rodar, o script fica em `~/.cache/gnome-style-setup/desktop-icons-ng/local_install.sh`
> depois do `git clone`.

> O Adwaita Colors é instalado do mesmo jeito: o script roda o `setup` do
> projeto, baixado do GitHub, com as permissões do seu usuário. Para auditar,
> veja `~/.cache/gnome-style-setup/Adwaita-colors/setup`.

## O que é instalado

| Categoria | Pacote/Fonte |
|---|---|
| Extensões GNOME (via dnf) | `gnome-shell-extension-dash-to-dock`, `gnome-shell-extension-blur-my-shell` |
| Extensão GNOME (compilada) | [Desktop Icons NG (DING)](https://gitlab.com/rastersoft/desktop-icons-ng) |
| Tema de ícones (só para o usuário) | [Adwaita Colors](https://github.com/dpejoh/Adwaita-colors) |
| Ferramentas | `gnome-extensions-app`, `gtk-update-icon-cache` |
| Build (para a DING) | `git`, `meson`, `ninja-build`, `gettext` |

## Personalização

O script já vem com valores prontos, mas alguns pontos podem ser ajustados
diretamente no arquivo antes de rodar:

- **Wallpaper**: há duas linhas comentadas no final do script — descomente
  e aponte para o caminho da sua imagem.
- **Tamanho dos ícones do dock**: ajuste o valor de
  `dash-max-icon-size` na seção do Dash to Dock.
- **Opções da área de trabalho** (tamanho dos ícones, mostrar/ocultar
  volumes, lixeira etc.): abra `gnome-extensions prefs ding@rastersoft.com`
  depois de rodar o script.

## Solução de problemas

- **Dock com cantos retos ou desencontrados**: o Blur My Shell e o Dash to
  Dock podem disputar o fundo do mesmo dock. Desligue o blur só no dock com
  `gsettings set org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur false`.
- **Erro "No such schema" no gsettings**: normalmente indica que a
  extensão correspondente não foi instalada via `dnf` (por exemplo, se
  você instalou manualmente por fora do script). Reinstale via
  `sudo dnf install gnome-shell-extension-<nome>`.
- **Extensão não aparece habilitada**: faça logout/login completo — o
  GNOME só reconhece extensões novas numa sessão de shell nova.
- **Ícones não aparecem na área de trabalho**: confirme que a extensão foi
  habilitada com `gnome-extensions enable ding@rastersoft.com` e faça
  logout/login.
- **Script recusa rodar com mensagem sobre sessão GNOME**: confirme que
  você está numa sessão gráfica GNOME de verdade (não SSH, não TTY, não
  outro desktop). O script checa a variável `$XDG_CURRENT_DESKTOP`.

## Desinstalar / reverter

```bash
./gnome-style-setup.sh --uninstall
```

Isso desabilita as extensões (Dash to Dock, Blur My Shell, DING), remove os
arquivos da DING, remove o serviço `gnome-accent-icons` e os temas do Adwaita
Colors, e reseta tema de ícones, botões de janela, hot corner, dock e blur para o
padrão do GNOME. Não remove os pacotes
instalados via `dnf` (são só desabilitados/resetados, não desinstalados do
sistema). Também não reverte a atualização do sistema (`dnf upgrade`).

Se preferir fazer isso manualmente:

```bash
# Desabilitar as extensões
gnome-extensions disable dash-to-dock@micxgx.gmail.com
gnome-extensions disable blur-my-shell@aunetx
gnome-extensions disable ding@rastersoft.com

# Remover a extensão de ícones da área de trabalho
rm -rf ~/.local/share/gnome-shell/extensions/ding@rastersoft.com

# Remover os ícones na cor de destaque
systemctl --user disable --now gnome-accent-icons.service
rm -f ~/.config/systemd/user/gnome-accent-icons.service ~/.local/bin/gnome-accent-icons
systemctl --user daemon-reload
gsettings reset org.gnome.desktop.interface icon-theme
rm -rf ~/.local/share/icons/Adwaita-{blue,teal,brown,green,orange,pink,purple,red,slate,yellow}

# Voltar aos botões de janela padrão do GNOME
gsettings reset org.gnome.desktop.wm.preferences button-layout

# Voltar o hot corner ao padrão
gsettings reset org.gnome.desktop.interface enable-hot-corners

# Voltar o dock e o blur ao padrão
gsettings reset-recursively org.gnome.shell.extensions.dash-to-dock
gsettings reset org.gnome.shell.extensions.blur-my-shell.panel blur
gsettings reset org.gnome.shell.extensions.blur-my-shell.dash-to-dock blur
gsettings reset org.gnome.shell.extensions.blur-my-shell.dash-to-dock static-blur
```

### Se você rodou uma versão anterior (v3)

A v3 também trocava a fonte para Inter e deixava o terminal Ptyxis
transparente. O `--uninstall` atual não mexe nisso. Para reverter:

```bash
gsettings reset org.gnome.desktop.interface font-name
gsettings reset org.gnome.desktop.interface document-font-name
gsettings reset org.gnome.desktop.wm.preferences titlebar-font
rm ~/.local/share/fonts/Inter*.otf && fc-cache -f

# troque <uuid> pelo valor de `gsettings get org.gnome.Ptyxis default-profile-uuid`
gsettings reset "org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/<uuid>/" opacity
```
