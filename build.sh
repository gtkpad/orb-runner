#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
# Trocar por rename mantém íntegro o script que outra sessão já abriu.
tmp=$(mktemp -d .runnerbay-build.XXXXXXXX)
trap 'rm -f "$tmp/runnerbay.sh" "$tmp/install.sh"; rmdir "$tmp"' EXIT
{
  cat src/{cli,github,inventory,runners}.sh src/providers/{orbstack,utm,tart,docker,native}.sh
  echo 'adjust_workflows() {'
  echo '  cd "$(git rev-parse --show-toplevel)"'
  echo "  python3 -I - \"\$systems\" \"\$mode\" <<'PY'"
  cat src/workflows.py
  printf 'PY\n}\nmain "$@"\n'
} > "$tmp/runnerbay.sh"
bash -n "$tmp/runnerbay.sh"
digest=$(shasum -a 256 < "$tmp/runnerbay.sh" | cut -d' ' -f1)
sed "s/^  local digest=.*/  local digest=$digest/" install.sh > "$tmp/install.sh"
bash -n "$tmp/install.sh"
chmod 755 "$tmp/runnerbay.sh" "$tmp/install.sh"
mv -f "$tmp/runnerbay.sh" runnerbay.sh
mv -f "$tmp/install.sh" install.sh
