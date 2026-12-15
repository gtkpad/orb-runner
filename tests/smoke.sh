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
cp -R build.sh src install.sh "$tmp/build/"
bash "$tmp/build/build.sh"
cmp runnerbay.sh "$tmp/build/runnerbay.sh"
cmp install.sh "$tmp/build/install.sh"
printf '\nif broken; then\n' >> "$tmp/build/src/cli.sh"
if bash "$tmp/build/build.sh" >"$tmp/out" 2>&1; then exit 1; fi
cmp runnerbay.sh "$tmp/build/runnerbay.sh"
cmp install.sh "$tmp/build/install.sh"
bash install.sh
bash install.sh
[ "$(grep -c '>>> runnerbay PATH' "$HOME/.zshrc")" = 1 ]
[ ! -e "$HOME/.local/bin/orb-runner" ] && [ ! -L "$HOME/.local/bin/orb-runner" ] || exit 1
cli=$HOME/.local/bin/runnerbay
"$cli" --help | grep -q -- --todos
reject() { if "$@" >"$tmp/out" 2>&1; then echo "unexpected success $*"; exit 1; fi; }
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
