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
cp "$base/.github/workflows/release.yml" .github/workflows/release.yml
git add .github
git -c user.name=test -c user.email=test@example.com commit -qm init
echo '# edited' >> .github/workflows/dirty.yml
python3 -I "$base/src/workflows.py" linux,windows,macos
cmp "$base/.github/workflows/release.yml" .github/workflows/release.yml
[ "$(grep -c USE_GITHUB_RUNNER "$file")" = 3 ]
grep -q "orbstack' }} # keep" "$file"
grep -q "runnerbay-macos-arm64" "$file"
grep -q "runnerbay-windows-arm64" "$file"
[ "$(grep -c 'runs-on: ubuntu-latest' "$file")" = 3 ]
if grep -q 'USE_GITHUB_RUNNER' .github/workflows/dirty.yml; then exit 1; fi

cp "$base/tests/fixtures/modes.yml" .github/workflows/modes.yml
git add .github/workflows/modes.yml
git -c user.name=test -c user.email=test@example.com commit -qm modes
for pair in linux:container macos:native; do
  git restore "$file" .github/workflows/modes.yml
  python3 -I "$base/src/workflows.py" "${pair%:*}" "${pair#*:}"
  cmp "$base/.github/workflows/release.yml" .github/workflows/release.yml
  [ "$(grep -c USE_GITHUB_RUNNER .github/workflows/modes.yml)" = 1 ]
  grep -q "runnerbay-${pair%:*}-${pair#*:}-arm64" .github/workflows/modes.yml
  grep -q 'runs-on: orbstack' .github/workflows/modes.yml
  grep -q "runs-on: 'ubuntu-24.04' # keep" "$file"
  if grep -q USE_GITHUB_RUNNER .github/workflows/dirty.yml; then exit 1; fi
done
