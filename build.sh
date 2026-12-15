#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
{
  cat src/{cli,github,inventory,runners}.sh src/providers/{orbstack,utm,tart,docker,native}.sh
  echo 'adjust_workflows() {'
  echo '  cd "$(git rev-parse --show-toplevel)"'
  echo "  python3 -I - \"\$systems\" \"\$mode\" <<'PY'"
  cat src/workflows.py
  printf 'PY\n}\nmain "$@"\n'
} > runnerbay.sh
bash -n runnerbay.sh
chmod +x runnerbay.sh
digest=$(shasum -a 256 < runnerbay.sh | cut -d' ' -f1)
sed "s/^  local digest=.*/  local digest=$digest/" install.sh > install.sh.new
cat install.sh.new > install.sh
rm install.sh.new
