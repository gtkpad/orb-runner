#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
base=$PWD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export HOME=$tmp GIT_CONFIG_NOSYSTEM=1
git init -q
mkdir -p .github/workflows
file=.github/workflows/jobs.yml
cp "$base/tests/fixtures/jobs.yml" "$file"
cp "$file" .github/workflows/dirty.yml
git add .github
git -c user.name=test -c user.email=test@example.com commit -qm init
echo '# edited' >> .github/workflows/dirty.yml
python3 -I "$base/src/workflows.py" linux,windows,macos
[ "$(grep -c USE_GITHUB_RUNNER "$file")" = 3 ]
grep -q "orbstack' }} # keep" "$file"
grep -q "runnerbay-macos-arm64" "$file"
grep -q "runnerbay-windows-arm64" "$file"
[ "$(grep -c 'runs-on: ubuntu-latest' "$file")" = 3 ]
if grep -q 'USE_GITHUB_RUNNER' .github/workflows/dirty.yml; then exit 1; fi
