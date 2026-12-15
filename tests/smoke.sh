#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export ZDOTDIR=$tmp HOME=$tmp SHELL=/bin/zsh PATH="$PWD/tests/mocks:$PATH" MOCK=$tmp
unset GH_TOKEN GITHUB_TOKEN
echo running > "$tmp/power"
echo stopped > "$tmp/mac"
echo stopped > "$tmp/win"
mkdir "$tmp/build"
cp -R build.sh VERSION src install.sh "$tmp/build/"
bash "$tmp/build/build.sh"
cmp runnerbay.sh "$tmp/build/runnerbay.sh"
cmp install.sh "$tmp/build/install.sh"
cp -R "$tmp/build" "$tmp/invalid"
for version in 01.1.0 0.1 0.1.0-rc.1; do
  printf '%s\n' "$version" > "$tmp/invalid/VERSION"
  if bash "$tmp/invalid/build.sh" >"$tmp/out" 2>&1; then exit 1; fi
  grep -q 'VERSION deve usar' "$tmp/out"
  cmp runnerbay.sh "$tmp/invalid/runnerbay.sh"
  cmp install.sh "$tmp/invalid/install.sh"
done
cp -R "$tmp/build" "$tmp/updated"
echo 'Nova versão' >> "$tmp/updated/src/SKILL.md"
bash "$tmp/updated/build.sh"
printf '\nif broken; then\n' >> "$tmp/build/src/cli.sh"
if bash "$tmp/build/build.sh" >"$tmp/out" 2>&1; then exit 1; fi
cmp runnerbay.sh "$tmp/build/runnerbay.sh"
cmp install.sh "$tmp/build/install.sh"
bash install.sh
bash install.sh
[ "$(grep -c '>>> runnerbay PATH' "$HOME/.zshrc")" = 1 ]
[ ! -e "$HOME/.local/bin/orb-runner" ] && [ ! -L "$HOME/.local/bin/orb-runner" ] || exit 1
cli=$HOME/.local/bin/runnerbay
version=$(<VERSION)
[ "$(cd "$tmp"; "$cli" --version)" = "RunnerBay $version" ]
[ ! -e "$tmp/calls" ] && [ ! -e "$tmp/.config/runnerbay" ] || exit 1
"$cli" --help | grep -q -- --version
"$cli" --help | grep -q -- --todos
"$cli" --help | grep -q 'runnerbay skill'
reject() { if "$@" >"$tmp/out" 2>&1; then echo "unexpected success $*"; exit 1; fi; }
reject "$cli" --version a/b
reject "$cli" --todos a/b
reject "$cli" --ajustar a/b
reject "$cli" --unknown
reject "$cli" register a/b --mode
reject "$cli" status --mode invalid
reject "$cli" stop linux --mode vm --mode vm
reject "$cli" a/public
"$cli" git@github.com:a/b.git | grep '1 de 1'
grep -q 'gha-repo-22' "$tmp/calls"
grep -q '/home/gha22/actions-runner' "$tmp/calls"
cmp "$cli" runnerbay.sh
# A skill não consulta provedores nem depende do checkout para exibir o guia.
cp "$tmp/calls" "$tmp/before"
cp "$tmp/.config/runnerbay/linux-22.json" "$tmp/inventory"
(
  cd "$tmp"
  [ ! -e .agents ] && [ ! -e .claude ] || exit 1
  "$cli" skill > guide
  "$cli" skill --help | grep -q -- --uninstall
  "$cli" skill --status | grep 'fora de um repositório'
  reject "$cli" skill --install
  reject "$cli" skill --uninstall
  reject "$cli" skill --install --local
  reject "$cli" skill --uninstall --local
  reject "$cli" skill --install --global --local
  reject "$cli" skill --install --global --uninstall
  reject "$cli" skill --install --global --target ../out
  reject "$cli" skill --install --global --target
  reject "$cli" skill --install --global --target agents --target claude
  reject "$cli" skill --status --global
  reject "$cli" skill --todos
  [ ! -e .agents ] && [ ! -e .claude ] || exit 1
  git init -q $'nome\n'
  (cd $'nome\n'; "$cli" skill --install --local --target claude)
  [ -f $'nome\n/.claude/skills/runnerbay/SKILL.md' ]
  a=.agents/skills/runnerbay/SKILL.md
  c=.claude/skills/runnerbay/SKILL.md
  "$cli" skill --install --global --target agents
  [ -f "$a" ] && [ ! -L "$a" ] && [ ! -e "$c" ] || exit 1
  grep -Fxq 'name: runnerbay' "$a"
  ln "$a" first
  "$cli" skill --global --install
  [ "$a" -ef first ] && [ ! "$a" -ef "$c" ] || exit 1
  cmp "$a" "$c"
  "$cli" skill --uninstall --target claude --global
  [ ! -e "$c" ] && [ -f "$a" ] || exit 1

  git init -q "meu projeto"
  cd "meu projeto"
  mkdir sub
  for f in AGENTS.md CLAUDE.md .gitignore; do echo original > "$f"; done
  (cd sub; "$cli" skill --install --local --target all)
  [ ! -e sub/.agents ] && [ ! -e sub/.claude ] || exit 1
  cmp "$a" "$HOME/$a"
  cmp "$a" "$c"
  (cd sub; "$cli" skill --status) > "$tmp/status"
  [ "$(grep -c ': instalada$' "$tmp/status")" = 3 ]
  "$cli" skill --uninstall --local
  "$cli" skill --uninstall --local
  [ ! -e "$a" ] && [ ! -e "$c" ] || exit 1
  mkdir -p "${c%/*}"
  echo externo > "$c"
  reject "$cli" skill --install --local
  [ ! -e "$a" ] && [ "$(cat "$c")" = externo ] || exit 1
  reject "$cli" skill --uninstall --local
  rm "$c"
  ln -s "$HOME/$a" "$c"
  reject "$cli" skill --install --local
  reject "$cli" skill --uninstall --local
  [ -L "$c" ] && [ ! -e "$a" ] || exit 1
  rm "$c"
  rmdir "${c%/*}"
  ln -s "$tmp/ausente" "${c%/*}"
  reject "$cli" skill --install --local
  rm "${c%/*}"
  mv .claude "$tmp/externo"
  ln -s "$tmp/externo" .claude
  reject "$cli" skill --install --local
  [ ! -e "$a" ] && [ ! -e "$c" ] || exit 1
  rm .claude

  "$cli" skill --install --local
  sed '1s/^/Alterado /' "$c" > "$tmp/edited"
  cp "$tmp/edited" "$c"
  "$cli" skill --status | grep 'conflito'
  reject "$cli" skill --uninstall --local
  reject "$tmp/updated/runnerbay.sh" skill --install --local
  cmp "$c" "$tmp/edited"
  cmp "$a" "$HOME/$a"
  "$tmp/updated/runnerbay.sh" skill --status --target agents | grep 'desatualizada'
  "$tmp/updated/runnerbay.sh" skill --install --local --target agents | grep 'Atualizada'
  grep -Fxq 'Nova versão' "$a"
  touch "${a%/*}/extra"
  "$cli" skill --uninstall --local --target agents
  [ -f "${a%/*}/extra" ] && [ ! -e "$a" ] || exit 1
  cmp "$c" "$tmp/edited"
  for f in AGENTS.md CLAUDE.md .gitignore; do [ "$(cat "$f")" = original ]; done
  "$cli" skill --uninstall --global
  [ ! -e "$HOME/$a" ] && [ ! -e "$HOME/$c" ] || exit 1
)
cmp src/guide.md "$tmp/guide"
cmp "$tmp/calls" "$tmp/before"
cmp "$tmp/.config/runnerbay/linux-22.json" "$tmp/inventory"
echo 'skill OK'
echo '# corrupt' >> "$tmp/build/runnerbay.sh"
reject bash "$tmp/build/install.sh"
cmp "$cli" runnerbay.sh
"$cli" register a/b | grep '1 de 1'
for setting in Restart=always RestartSec=5 KillMode=control-group StartLimitIntervalSec=120 StartLimitBurst=5; do
  grep -Fxq "$setting" "$tmp/service.sh"
done
RELOAD_FAILURE=1 reject "$cli" register a/b
entry=$tmp/.config/runnerbay/linux-22.json
jq -e '.mode=="vm"' "$entry" >/dev/null
jq 'del(.mode)' "$entry" > "$tmp/legacy"
cp "$tmp/legacy" "$entry"
"$cli" status linux --mode vm | grep 'modo=vm'
cmp "$tmp/legacy" "$entry"
reject "$cli" --compartilhar a/b
reject "$cli" register a/b a/public
grep '1 de 2' "$tmp/out"
RID=9 reject "$cli" a/b
OWNER=wrong reject "$cli" a/b
touch "$tmp/error"
reject "$cli" a/b
rm "$tmp/error"
if grep -q '^create ' "$tmp/calls"; then exit 1; fi
touch "$tmp/removed"
"$cli" a/b
if grep -r 'fake-secret' "$tmp/calls" "$tmp/.config"; then exit 1; fi
BUSY=true reject "$cli" stop linux
touch "$tmp/api-error"
reject "$cli" stop linux
rm "$tmp/api-error"
[ "$(cat "$tmp/power")" = running ]
"$cli" stop linux a/b
"$cli" status | grep 'máquina=stopped'
[ "$(cat "$tmp/power")" = stopped ]
"$cli" register a/b
"$cli" restart linux
"$cli" logs linux
SPACE=2 reject "$cli" install --os macos
for os in macos windows; do
  export LABEL=runnerbay-$os-arm64 NAME=runnerbay-$os-22
  if [ "$os" = macos ]; then echo running > "$tmp/mac"; else echo started > "$tmp/win"; fi
  "$cli" register a/b --os "$os"
  "$cli" status "$os" | grep 'serviço=active'
  "$cli" restart "$os"
  "$cli" stop "$os"
done
echo running > "$tmp/mac"
reject "$cli" start windows
unset NAME LABEL
export VM=gha-user-1 OWNER=owner-1
mv "$tmp/.config/runnerbay" "$tmp/previous"
"$cli" --compartilhar a/b
"$cli" stop linux | grep 'afeta a/b'
jq '.repo="a/public" | .id="23" | .runner="8"' "$tmp/.config/runnerbay/linux-22.json" > "$tmp/.config/runnerbay/linux-23.json"
reject "$cli" --compartilhar a/b
grep -q 'privado ativo' "$tmp/out"
reject "$cli" start linux a/b
grep -q 'privado ativo' "$tmp/out"
[ "$(cat "$tmp/power")" = stopped ]
echo 'smoke OK'
bash tests/workflows.sh
mkdir "$tmp/seed"
( source src/providers/utm.sh; scope=repo-22; windows_seed "$tmp/seed" )
python3 -I -c 'import xml.etree.ElementTree as ET, sys; ET.parse(sys.argv[1])' "$tmp/seed/Autounattend.xml"
