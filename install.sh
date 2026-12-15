#!/bin/bash
# Instala somente a CLI. Uso local: bash install.sh
# Pelo GitHub: curl -fsSL "https://raw.githubusercontent.com/gtkpad/orb-runner/main/install.sh" | bash
set -euo pipefail

fail() { printf 'Erro: %s\n' "$*" >&2; exit 1; }

# A chamada final só executa quando a função inteira tiver sido recebida.
install_cli() {
  local repo ref source_dir source_file bin dest profile shell_name update_path
  case "${1:-}" in
    -h|--help)
      printf '%s\n' 'Uso: bash install.sh [DONO/REPOSITORIO [REF]]' \
        'Sem argumentos, instala o orb-runner.sh que está ao lado deste arquivo.' \
        'Via curl, sem argumentos, instala de gtkpad/orb-runner (referência: main).' \
        'Com um repositório público, baixa o arquivo da referência informada (padrão: main).' \
        'Destino: ~/.local/bin/orb-runner. Execute sem sudo.'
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
      source_file=$source_dir/orb-runner.sh
      [ -f "$source_file" ] || fail 'Mantenha install.sh e orb-runner.sh na mesma pasta ou informe DONO/REPOSITORIO.'
    else
      repo=gtkpad/orb-runner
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
  dest=$bin/orb-runner
  mkdir -p "$bin"
  if [ -L "$dest" ] || { [ -e "$dest" ] && { [ ! -f "$dest" ] || ! grep -Fq '# GitHub Actions no OrbStack.' "$dest"; }; }; then
    fail "Já existe outro arquivo ou link em $dest. Confira o destino antes de instalar."
  fi

  temp=$(mktemp "$bin/.orb-runner.XXXXXXXX")
  # temp permanece disponível para a limpeza se o download falhar.
  trap 'rm -f "$temp"' EXIT
  if [ -n "$repo" ]; then
    printf 'Baixando %s (%s)...\n' "$repo" "$ref"
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 --connect-timeout 15 --max-time 120 \
      "https://raw.githubusercontent.com/$repo/$ref/orb-runner.sh" -o "$temp" ||
      fail 'Falha no download. Confira o repositório público, a referência e o nome orb-runner.sh.'
  else
    cat "$source_file" > "$temp"
  fi
  if ! grep -Fq '# GitHub Actions no OrbStack.' "$temp" ||
     ! grep -Fq 'install_runner()' "$temp" ||
     ! grep -Fq 'setup_repo "' "$temp" ||
     ! /bin/bash -n "$temp"; then
    fail 'O conteúdo recebido não corresponde ao orb-runner.sh esperado.'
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
  printf '%s\n' 'Teste com orb-runner --help. Nenhuma máquina ou runner foi criado.'
}

install_cli "$@"
