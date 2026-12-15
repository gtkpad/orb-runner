#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=$(<VERSION)
[[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || {
  printf '%s\n' 'Erro: VERSION deve usar MAJOR.MINOR.PATCH sem zeros à esquerda.' >&2
  exit 1
}
# Trocar por rename mantém íntegro o script que outra sessão já abriu.
tmp=$(mktemp -d .runnerbay-build.XXXXXXXX)
trap 'rm -f "$tmp/runnerbay.sh" "$tmp/install.sh"; rmdir "$tmp"' EXIT
{
  cat src/{cli,skill,github,inventory,runners}.sh src/providers/{orbstack,utm,tart,docker,native}.sh
  echo "skill_guide() { cat <<'GUIDE'"
  cat src/guide.md
  printf 'GUIDE\n}\n'
  echo "skill_content() { cat <<'SKILL'"
  cat src/SKILL.md
  skill_digest=$(shasum -a 256 < src/SKILL.md | cut -d' ' -f1)
  printf '<!-- runnerbay:sha256=%s -->\nSKILL\n}\n' "$skill_digest"
  echo 'adjust_workflows() {'
  echo '  cd "$(git rev-parse --show-toplevel)"'
  echo "  python3 -I - \"\$systems\" \"\$mode\" <<'PY'"
  cat src/workflows.py
  printf 'PY\n}\nreadonly RUNNERBAY_VERSION=%s\nmain "$@"\n' "$version"
} > "$tmp/runnerbay.sh"
bash -n "$tmp/runnerbay.sh"
digest=$(shasum -a 256 < "$tmp/runnerbay.sh" | cut -d' ' -f1)
sed "s/^  local digest=.*/  local digest=$digest/" install.sh > "$tmp/install.sh"
bash -n "$tmp/install.sh"
chmod 755 "$tmp/runnerbay.sh" "$tmp/install.sh"
mv -f "$tmp/runnerbay.sh" runnerbay.sh
mv -f "$tmp/install.sh" install.sh
