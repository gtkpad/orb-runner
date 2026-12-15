#!/bin/bash
# Instala somente a CLI. Uso local: bash install.sh
# Pelo GitHub: curl -fsSL "https://raw.githubusercontent.com/gtkpad/runnerbay/main/install.sh" | bash
set -euo pipefail

fail() { printf 'Erro: %s\n' "$*" >&2; exit 1; }

# A chamada final só executa quando a função inteira tiver sido recebida.
install_cli() {
  local repo ref source_dir source_file bin dest profile shell_name update_path
  case "${1:-}" in
    -h|--help)
      printf '%s\n' 'Uso: bash install.sh [DONO/REPOSITORIO [REF]]' \
        'Sem argumentos, instala o runnerbay.sh que está ao lado deste arquivo.' \
        'Via curl, sem argumentos, instala de gtkpad/runnerbay (referência: main).' \
        'Com um repositório público, baixa o arquivo da referência informada (padrão: main).' \
        'Destino: ~/.local/bin/runnerbay. Execute sem sudo.'
      return 0 ;;
  esac
  [ "$#" -le 2 ] || fail 'Use bash install.sh [DONO/REPOSITORIO [REF]].'
  [ "$(uname -s)" = Darwin ] || fail 'Este instalador é para macOS.'
  [ "$(id -u)" != 0 ] || fail 'Execute sem sudo, com seu usuário do Mac.'
  repo=${1:-}
  ref=${2:-main}
  if [ -z "$repo" ]; then
    if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
      source_dir=$(CDPATH="" cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
      source_file=$source_dir/runnerbay.sh
      [ -f "$source_file" ] || fail 'Mantenha install.sh e runnerbay.sh na mesma pasta ou informe DONO/REPOSITORIO.'
    else
      repo=gtkpad/runnerbay
    fi
  fi
  if [ -n "$repo" ]; then
    [[ "$repo" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$ ]] &&
      [ "${repo#*/}" != '.' ] && [ "${repo#*/}" != '..' ] ||
      fail 'Informe o repositório como DONO/NOME, sem a URL.'
    [[ "$ref" =~ ^[a-zA-Z0-9_][a-zA-Z0-9._/-]*$ && "$ref" != *..* ]] ||
      fail 'Referência inválida. Use uma branch, uma tag ou um SHA de commit.'
  fi

  bin=$HOME/.local/bin
  dest=$bin/runnerbay
  mkdir -p "$bin"
  local alias_path=$bin/orb-runner target
  for target in "$dest" "$alias_path"; do
    if [ -L "$target" ]; then
      [ "$target" = "$alias_path" ] && [ "$(readlink "$target")" = runnerbay ] || fail "Link inesperado: $target"
    elif [ -e "$target" ]; then
      [ -f "$target" ] && grep -Eq '^# (GitHub Actions no OrbStack|RunnerBay CLI)\.' "$target" || fail "Destino ocupado: $target"
    fi
  done

  temp=$(mktemp "$bin/.runnerbay.XXXXXXXX")
  # temp permanece disponível para a limpeza se o download falhar.
  trap 'rm -f "$temp"' EXIT
  if [ -n "$repo" ]; then
    printf 'Baixando %s (%s)...\n' "$repo" "$ref"
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 --connect-timeout 15 --max-time 120 \
      "https://raw.githubusercontent.com/$repo/$ref/runnerbay.sh" -o "$temp" ||
      fail 'Falha no download. Confira o repositório público, a referência e o nome runnerbay.sh.'
  else
    cat "$source_file" > "$temp"
  fi
  local digest=09253c8863c73a4b45ce186296366fdaf64fce77cda6f61843d0e7b46eef4682
  if [ "$(shasum -a 256 < "$temp" | cut -d' ' -f1)" != "$digest" ] || ! /bin/bash -n "$temp"; then
    fail 'SHA-256 ou sintaxe inválida. Use install.sh e runnerbay.sh da mesma revisão.'
  fi
  chmod 0755 "$temp"

  shell_name=${SHELL:-/bin/zsh}
  shell_name=${shell_name##*/}
  profile=''
  update_path=no
  case ":$PATH:" in
    *":$bin:"*) ;;
    *)
      case "$shell_name" in
        zsh) profile=${ZDOTDIR:-$HOME}/.zshrc ;;
        bash)
          profile=$HOME/.bash_profile
          if [ ! -f "$profile" ]; then
            if [ -f "$HOME/.bash_login" ]; then profile=$HOME/.bash_login
            elif [ -f "$HOME/.profile" ]; then profile=$HOME/.profile
            fi
          fi ;;
      esac
      if [ -n "$profile" ]; then
        if [ ! -f "$profile" ] || ! grep -Fqx '# >>> orb-runner PATH >>>' "$profile"; then
          update_path=yes
        fi
      fi ;;
  esac

  mv -f "$temp" "$dest"
  if [ ! -L "$alias_path" ]; then
    ln -s runnerbay "$temp"
    mv -f "$temp" "$alias_path"
  fi
  trap - EXIT
  printf 'Comando instalado em %s\n' "$dest"
  if [ "$update_path" = yes ]; then
    cat >> "$profile" <<'PROFILE'

# >>> orb-runner PATH >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
# <<< orb-runner PATH <<<
PROFILE
    printf 'PATH configurado em %s para novas sessões.\n' "$profile"
  fi
  case ":$PATH:" in
    *":$bin:"*) ;;
    *)
      if [ -z "$profile" ]; then
        printf 'Inclua %s no PATH do seu shell.\n' "$bin"
      fi
      printf '%s\n' "Para usar agora no zsh ou Bash, execute: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
  esac
  printf '%s\n' 'Teste com runnerbay --help. Nenhuma máquina ou runner foi criado.'
}

install_cli "$@"
