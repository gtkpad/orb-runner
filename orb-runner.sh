#!/bin/bash
# GitHub Actions no OrbStack. Execute no macOS com bash, sem sudo.
# Compatível com o Bash 3.2 do macOS. Nenhum login interativo no Linux.
set +x
set -euo pipefail
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.orbstack/bin:/Applications/OrbStack.app/Contents/MacOS/bin"
export GH_HOST=github.com
unset GH_DEBUG
fail() { printf 'Erro: %s\n' "$*" >&2; exit 1; }
log() { printf '\n→ %s\n' "$*"; }
usage() {
  cat <<'HELP'
Requer macOS, OrbStack atualizado e GitHub CLI com administração dos projetos.
Com Homebrew, ferramentas ausentes são instaladas. Use projetos privados de confiança.
Uso no Mac, a partir de um clone GitHub ou informando os projetos:
  bash orb-runner.sh                      Detecta o origin e instala o runner.
  bash orb-runner.sh --ajustar            Também ajusta workflows locais compatíveis.
  bash orb-runner.sh dono/repo            Aceita também uma URL do GitHub.
  bash orb-runner.sh --compartilhar dono/api dono/web
  bash orb-runner.sh --todos [--compartilhar]

--todos          Todos os seus repositórios pessoais privados, ativos e acessíveis.
                 Rode novamente para incluir novos projetos.
--compartilhar   Uma máquina por conta, com um serviço e usuário por repositório.
                 Use apenas entre projetos de confiança. O Docker é compartilhado.
                 Sem esta opção, cada repositório tem sua própria máquina.
--ajustar        Somente no clone atual, sem argumentos de repositório.
                 Troca runs-on simples de ubuntu-latest e ubuntu-24.04.
                 Não faz commit nem push. Para voltar ao GitHub depois, defina
                 a variável de repositório USE_GITHUB_RUNNER como true.
-h, --help       Mostra esta ajuda.

Use sempre o mesmo modo ao repetir a instalação. Não migra nem apaga máquinas.
O Mac deve estar acordado e o OrbStack ativo para receber jobs.
HELP
}

all=0; shared=0; patch=0; count=0; targets=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --todos) all=1 ;;
    --compartilhar) shared=1 ;;
    --ajustar) patch=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) fail "Opção inválida: $1. Veja --help." ;;
    *) targets[count]=$1; count=$((count+1)) ;;
  esac
  shift
done
[ "$all" -eq 0 ] || [ "$count" -eq 0 ] || fail 'Use --todos ou informe os repositórios.'
[ "$patch" -eq 0 ] || [ $((all+count)) -eq 0 ] || fail 'Use --ajustar dentro de um único clone, sem listar repositórios.'
[ "$(uname -s)" = Darwin ] || fail 'Execute no Terminal do Mac.'
[ "$(id -u)" != 0 ] || fail 'Execute como seu usuário do Mac, sem sudo.'

need_brew() {
  command -v brew >/dev/null 2>&1 || fail 'Para instalar ferramentas ausentes, instale o Homebrew em https://brew.sh ou instale gh e OrbStack diretamente.'
}
if ! command -v gh >/dev/null 2>&1; then
  need_brew
  log 'Instalando GitHub CLI pelo Homebrew'
  brew install gh
fi
if ! gh api user --silent 2>/dev/null; then
  [ -z "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ] || fail 'O token definido no ambiente não autenticou no GitHub. Confira GH_TOKEN ou GITHUB_TOKEN.'
  log 'Autorize o GitHub CLI no navegador do Mac'
  gh auth login --hostname github.com --web --git-protocol https --skip-ssh-key
fi
account=$(gh api user --jq '.login')
log "Conta ativa no GitHub: $account"

if [ "$all" = 1 ]; then
  rows=$(gh api --paginate 'user/repos?affiliation=owner&visibility=private&per_page=100' \
    --jq '.[] | select(.owner.type == "User" and .archived == false and .disabled == false and .private == true) | .full_name')
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    targets[count]=$item; count=$((count+1))
  done <<<"$rows"
  [ "$count" -gt 0 ] || fail 'Nenhum repositório pessoal privado e ativo disponível.'
elif [ "$count" -eq 0 ]; then
  origin=$(git remote get-url origin 2>/dev/null || true)
  if [ -z "$origin" ]; then
    [ "$patch" = 0 ] || fail 'Execute --ajustar na pasta do projeto com um origin do GitHub.'
    printf 'Repositório privado (dono/nome): ' >&2
    IFS= read -r origin || fail 'Informe dono/nome na linha de comando.'
  fi
  targets[0]=$origin; count=1
fi

# O Mac só envia o token efêmero de registro ao processo de configuração.
# Os comandos de administração usam a conta root da máquina selecionada.
guest() { orb -m "$machine" -u root "$@"; }
start_orb() {
  if ! command -v orb >/dev/null 2>&1; then
    if [ ! -d /Applications/OrbStack.app ] && [ ! -d "$HOME/Applications/OrbStack.app" ]; then
      need_brew
      log 'Instalando OrbStack pelo Homebrew'
      brew install --cask orbstack
    fi
    log 'Conclua a abertura inicial do OrbStack no Mac se for solicitado'
    open -a OrbStack
    for ((i=0; i<120; i++)); do
      if command -v orb >/dev/null 2>&1; then break; fi
      sleep 1
    done
    command -v orb >/dev/null 2>&1 || fail 'Conclua a configuração do OrbStack e execute novamente.'
  fi
  orb start
}
prepare_machine() {
  local created=0 marker
  if orb info "$machine" >/dev/null 2>&1; then
    log "Verificando máquina existente: $machine"
    guest true || fail "Não consegui iniciar $machine."
  else
    log "Criando Ubuntu 24.04 isolado: $machine"
    orb create --isolated ubuntu:noble "$machine" || fail 'Confira se o OrbStack está atualizado. O modo isolado é necessário.'
    created=1
  fi
  if [ "$created" = 1 ]; then
    # shellcheck disable=SC2016
    guest bash -c 'printf "%s\n" "$1" > /etc/orb-actions-owner' _ "$scope"
  fi
  marker=$(guest cat /etc/orb-actions-owner 2>/dev/null || true)
  [ "$marker" = "$scope" ] || fail "A máquina $machine já existe e não pertence a esta instalação. Nada foi substituído."
  guest bash -s <<'LINUX'
set -euo pipefail
cd /
[ ! -d /mnt/mac/Users ] || { echo 'Compartilhamento com o Mac encontrado. Verifique o isolamento.' >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
if [ ! -f /var/lib/orb-actions-ready-v1 ]; then
  echo 'Preparando Git, Python, compiladores, Docker Engine, Compose e Buildx...'
  apt() { apt-get -o Acquire::Retries=3 -o DPkg::Lock::Timeout=180 -q "$@"; }
  apt update
  apt install -y --no-install-recommends ca-certificates curl git git-lfs jq tar gzip unzip zip \
    openssh-client build-essential python3 python3-venv python3-pip libicu74 libssl3t64 \
    libkrb5-3 zlib1g liblttng-ust1t64 libunwind8 rsync
  install -dm0755 /etc/apt/keyrings
  curl -fsSL --retry 3 https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod 0644 /etc/apt/keyrings/docker.asc
  cat > /etc/apt/sources.list.d/docker.sources <<REPO
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: noble
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
REPO
  apt update
  apt install -y --no-install-recommends docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker.service
  docker compose version
  docker buildx version
  docker run --rm hello-world >/dev/null || {
    echo 'Falha no teste do Docker. Confira a rede, o Docker Hub e a versão do OrbStack (2.2.2 ou mais recente).' >&2
    exit 1
  }
  touch /var/lib/orb-actions-ready-v1
else
  systemctl start docker.service
  docker info >/dev/null
fi
LINUX
}

install_runner() {
  local state arch release version sha runner_id status unit attempt
  state=$(guest bash -s -- "$user" "$dir" <<'LINUX'
set -euo pipefail
user=$1; dir=$2
cd /
if ! id "$user" >/dev/null 2>&1; then
  useradd --create-home --shell /bin/bash --groups docker "$user"
fi
[ "$(getent passwd "$user" | cut -d: -f6)" = "/home/$user" ]
runuser -u "$user" -- docker info >/dev/null
if [ -s "$dir/.runner" ]; then echo registered; else echo new; fi
LINUX
)
  if [ "$state" = new ]; then
    case "$(guest dpkg --print-architecture)" in
      amd64) arch=x64 ;;
      arm64) arch=arm64 ;;
      *) fail 'Arquitetura Linux incompatível com esta instalação.' ;;
    esac
    release=$(gh api repos/actions/runner/releases/latest --jq \
      ". as \$release | .assets[] | select(.name == (\"actions-runner-linux-$arch-\" + (\$release.tag_name | ltrimstr(\"v\")) + \".tar.gz\")) | [\$release.tag_name,.digest] | @tsv")
    IFS=$'\t' read -r version sha <<<"$release"
    [[ "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && "$sha" =~ ^sha256:[a-f0-9]{64}$ ]] || fail 'A versão oficial ou o SHA-256 do runner não foi encontrado.'
    log "Instalando runner $version para Linux $arch"
    guest bash -s -- "$user" "$dir" "$version" "$arch" "${sha#sha256:}" <<'LINUX'
set -euo pipefail
user=$1; dir=$2; version=$3; arch=$4; checksum=$5
archive=actions-runner-linux-$arch-${version#v}.tar.gz
install -d -m 0700 /var/cache/orb-actions
cd /var/cache/orb-actions
if ! echo "$checksum  $archive" | sha256sum --check --status 2>/dev/null; then
  part=$(mktemp .download.XXXXXXXX)
  trap 'rm -f "$part"' EXIT
  curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 \
    "https://github.com/actions/runner/releases/download/$version/$archive" -o "$part"
  echo "$checksum  $part" | sha256sum --check
  mv "$part" "$archive"
fi
install -d -m 0700 -o "$user" -g "$(id -gn "$user")" "$dir"
runuser -u "$user" -- tar -xzf - -C "$dir" < "$archive"
LINUX
    log "Registrando $repo pelo GitHub CLI"
    # shellcheck disable=SC2016
    gh api --method POST "repos/$repo/actions/runners/registration-token" --jq '.token' |
      orb -m "$machine" -u "$user" bash -c '
        set +x
        set -euo pipefail
        cd "$1"
        IFS= read -r ACTIONS_RUNNER_INPUT_TOKEN || [ -n "${ACTIONS_RUNNER_INPUT_TOKEN:-}" ]
        [ -n "$ACTIONS_RUNNER_INPUT_TOKEN" ] && [ "$ACTIONS_RUNNER_INPUT_TOKEN" != null ] || exit 1
        export ACTIONS_RUNNER_INPUT_TOKEN
        exec ./config.sh --unattended --url "https://github.com/$2" --name "$3" --labels orbstack --work _work
      ' _ "$dir" "$repo" "$runner_name"
  elif [ "$state" != registered ]; then
    fail 'Não consegui determinar o estado do runner.'
  fi
  runner_id=$(guest jq -er '.agentId' "$dir/.runner")
  [[ "$runner_id" =~ ^[0-9]+$ ]] || fail 'Registro local inválido.'
  status=$(gh api "repos/$repo/actions/runners/$runner_id" --jq '.name') ||
    fail 'Registro ausente ou sem acesso. Verifique os runners nas configurações do repositório.'
  [ "$status" = "$runner_name" ] || fail 'O registro local não corresponde ao runner no GitHub.'
  guest bash -s -- "$user" "$dir" <<'LINUX'
set -euo pipefail
cd "$2"
if [ ! -s .service ]; then ./svc.sh install "$1"; fi
unit=$(cat .service)
[[ "$unit" == actions.runner.*.service && "$unit" != */* ]]
systemctl enable --now "$unit"
systemctl is-active --quiet "$unit"
LINUX
  unit=$(guest cat "$dir/.service")
  [[ "$unit" =~ ^actions\.runner\.[a-zA-Z0-9_.-]+\.service$ ]] || fail 'Nome de serviço inesperado.'
  log 'Conferindo a conexão com o GitHub'
  for ((attempt=0; attempt<20; attempt++)); do
    status=$(gh api "repos/$repo/actions/runners/$runner_id" --jq '.status' || true)
    if [ "$status" = online ]; then
      printf '✓ %s online em %s\n  https://github.com/%s/settings/actions/runners\n' "$repo" "$machine" "$repo"
      printf '  Logs no Mac: orb -m %s -u root journalctl -u %s -n 40 --no-pager\n' "$machine" "$unit"
      return 0
    fi
    sleep 3
  done
  guest journalctl -u "$unit" -n 20 --no-pager >&2 || true
  fail "O GitHub ainda não confirmou $runner_name online. Execute novamente para verificar."
}

setup_repo() {
  local repo meta owner_id repo_id private archived disabled machine scope user dir runner_name
  repo=${1%/}
  case "$repo" in
    https://github.com/*) repo=${repo#https://github.com/}; repo=${repo%.git} ;;
    git@github.com:*) repo=${repo#git@github.com:}; repo=${repo%.git} ;;
    ssh://git@github.com/*) repo=${repo#ssh://git@github.com/}; repo=${repo%.git} ;;
  esac
  [[ "$repo" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] && [ "${repo#*/}" != '..' ] && [ "${repo#*/}" != '.' ] ||
    fail 'Use dono/repositório ou uma URL do github.com.'
  meta=$(gh api "repos/$repo" --jq '[.full_name,.owner.id,.id,.private,.archived,.disabled] | @tsv') ||
    fail "Sem acesso a $repo. Verifique a conta do gh e a permissão repo."
  IFS=$'\t' read -r repo owner_id repo_id private archived disabled <<<"$meta"
  [[ "$repo_id" =~ ^[0-9]+$ && "$owner_id" =~ ^[0-9]+$ ]] || fail 'GitHub não retornou os identificadores.'
  [ "$private" = true ] && [ "$archived" = false ] && [ "$disabled" = false ] ||
    fail "$repo não é um repositório privado ativo. Nenhum runner foi instalado para ele."
  if [ "$all" = 1 ] && [ "${repo%%/*}" != "$account" ]; then
    fail 'O proprietário mudou desde a listagem. Execute novamente.'
  fi
  log "Preparando $repo"
  gh api "repos/$repo/actions/runners?per_page=1" --silent ||
    fail "Verifique o acesso administrativo do gh aos runners de $repo."
  if [ "$shared" = 1 ]; then
    machine=gha-user-$owner_id; scope=owner-$owner_id
  else
    machine=gha-repo-$repo_id; scope=repo-$repo_id
  fi
  user=gha$repo_id; dir=/home/$user/actions-runner
  runner_name=orb-$repo_id
  prepare_machine
  install_runner
}

adjust_workflows() {
  log 'Verificando workflows locais com runs-on fixo'
  cd "$(git rev-parse --show-toplevel)"
  python3 -I - <<'PY'
import os, re, subprocess, tempfile
from pathlib import Path

def git(*args):
    return subprocess.check_output(["git", *args])

def adjust(text):
    # Só aceita blocos jobs > id > runs-on. Preserva os comentários e as quebras.
    jobs = job = prop = None
    out = []
    changed = other = 0
    for line in text.splitlines(True):
        s = line.lstrip(" ")
        n = len(line) - len(s)
        if not s.strip() or s.startswith("#"):
            out.append(line)
            continue
        if jobs is not None and n <= jobs:
            jobs = job = prop = None
        if n == 0 and re.fullmatch(r"jobs:\s*(?:#.*)?", s.rstrip("\r\n")):
            jobs = n
        elif jobs is not None:
            if job is not None and n <= job:
                job = prop = None
            if job is None and re.fullmatch(r"[a-zA-Z_][\w-]*:\s*(?:#.*)?", s.rstrip("\r\n")):
                job = n
            elif job is not None:
                if prop is None:
                    prop = n
                if n == prop and re.match(r"runs-on\s*:", s):
                    hit = re.match(r"""^(runs-on\s*:\s*)(['"]?)(ubuntu-latest|ubuntu-24\.04)\2(?=[ \t]*(?:#.*)?\r?\n?$)""", s)
                    if hit:
                        expr = "${{ vars.USE_GITHUB_RUNNER == 'true' && '" + hit[3] + "' || 'orbstack' }}"
                        line = " " * n + hit[1] + expr + s[hit.end():]
                        changed += 1
                    elif "orbstack" not in s:
                        other += 1
        out.append(line)
    return "".join(out), changed, other

total = 0
for raw in git("ls-files", "-z", "--", ".github/workflows/").split(b"\0"):
    if not raw:
        continue
    p = Path(os.fsdecode(raw))
    if p.parent != Path(".github/workflows") or p.suffix not in (".yml", ".yaml"):
        continue
    if p.is_symlink() or not p.is_file() or any(d.is_symlink() for d in p.parents):
        continue
    if git("status", "--porcelain", "--", str(p)) or git("ls-files", "-v", "--", str(p))[:2] != b"H ":
        print("Preservado (alterações locais):", p)
        continue
    before = p.read_bytes()
    if before != git("show", "HEAD:" + str(p)):
        print("Preservado (diferença no conteúdo local):", p)
        continue
    updated, count, skipped = adjust(before.decode("utf-8"))
    if skipped:
        print(f"{p}: {skipped} seleção(ões) de runner mantida(s). Confira matrizes e outros sistemas.")
    if count:
        with tempfile.NamedTemporaryFile(dir=p.parent, delete=False) as fp:
            temp = Path(fp.name)
            fp.write(updated.encode("utf-8"))
        try:
            temp.chmod(p.stat().st_mode & 0o777)
            if p.read_bytes() != before:
                raise SystemExit(f"Arquivo modificado durante a operação: {p}")
            os.replace(temp, p)
        finally:
            if temp.exists():
                temp.unlink()
        print(f"{p}: {count} job(s) ajustado(s)")
        total += count
if total:
    print("Confira git diff -- .github/workflows, faça commit e push para ativar.")
    print("Para usar o GitHub novamente, defina USE_GITHUB_RUNNER=true nas variáveis do repositório.")
else:
    print("Nenhum job compatível para ajustar. Os arquivos foram preservados.")
PY
}

if [ "$shared" = 1 ]; then
  log 'Modo compartilhado. O grupo docker dá controle da máquina aos jobs. Use somente projetos de confiança.'
fi
if [ "$patch" = 1 ]; then
  python3 -I -c 'import sys; sys.exit(sys.version_info < (3, 8))' || fail 'Ajuste local requer Python 3.8+ no Mac.'
fi
start_orb
errors=0; done_count=0
for target in "${targets[@]}"; do
  # Um projeto com erro não interrompe os demais. Cada subshell usa errexit.
  set +e
  ( set -e; setup_repo "$target" )
  result=$?
  set -e
  if [ "$result" != 0 ]; then
    errors=$((errors+1))
    printf 'Falha no projeto %d de %d. Confira a mensagem acima.\n' "$((done_count+1))" "$count" >&2
  fi
  done_count=$((done_count+1))
done
printf '\n%d de %d runner(s) confirmado(s) online.\n' "$((count-errors))" "$count"
[ "$errors" = 0 ] || exit 1
if [ "$patch" = 1 ]; then
  adjust_workflows
else
  printf '%s\n' 'Workflows intactos. Use runs-on: [self-hosted, linux, orbstack] nos jobs que devem ir para o Mac.' \
    'Para ajustar os jobs Ubuntu compatíveis, repita a instalação com --ajustar no clone local, mantendo o mesmo modo de máquina.'
fi
