macos_install() {
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || fail 'Tart exec exige macOS 14+.'
  if ! command -v tart >/dev/null; then need_brew; brew install cirruslabs/cli/tart; fi
  local installed
  installed=$(tart --version)
  [[ "$installed" =~ ^([0-9]+)\.([0-9]+)\. ]] && (( BASH_REMATCH[1]>2 || (BASH_REMATCH[1]==2 && BASH_REMATCH[2]>=43) )) || fail 'Requer Tart 2.43+.'
  tart exec --help | grep -q -- '-i' || fail 'Atualize Tart para usar stdin.'
}

macos_power() {
  power=$(tart list --source local --format json | jq -er --arg m "$machine" '
    map(select(.Name==$m)) | if length==0 then "absent" elif length==1 then .[0].State|ascii_downcase else error("duplicada") end')
}

mac() { tart exec "$machine" /bin/bash -ec "$@"; }

macos_start() {
  nohup env -u GH_TOKEN -u GITHUB_TOKEN tart run --no-graphics "$machine" </dev/null >"$root/$machine.log" 2>&1 &
  local pid=$! i
  for ((i=0;i<120;i++)); do
    kill -0 "$pid" || fail "Confira $root/$machine.log"
    if mac 'test "$(uname -m)" = arm64 && test "$(id -u)" != 0 && launchctl print gui/$(id -u) >/dev/null' 2>/dev/null; then return; fi
    sleep 2
  done
  fail 'Guest Agent ou login automático indisponível.'
}

macos_stop() { tart stop "$machine"; }
macos_verify() {
  [ "$(mac 'test "$(uname -m)" = arm64 && cat ~/.runnerbay-owner')" = "$scope" ] || fail 'VM Tart incompatível.'
}

macos_prepare() {
  if [ "$power" = absent ]; then
    TART_NO_AUTO_PRUNE=1 tart clone ghcr.io/cirruslabs/macos-sequoia-base@sha256:9221c8e58f8c16d20571fd17ea6ede7655cfb0256a9a5efc947bf81280949738 "$machine"
    macos_start
    mac 'set -C; echo "$1" > ~/.runnerbay-owner' _ "$scope"
  elif [ "$power" = stopped ]; then
    macos_start
  fi
  macos_verify
}

macos_identity() {
  runner_id=$(mac 'cd ~/actions-runner
    test "$(plutil -extract agentName raw .runner)" = "$1"
    test "$(plutil -extract gitHubUrl raw .runner)" = "$2"
    plutil -extract agentId raw .runner' _ "$runner_name" "https://github.com/$repo")
}

macos_register() {
  local state
  state=$(mac 'if test -s ~/actions-runner/.runner; then echo existing; else echo new; fi')
  if [ "$state" = new ]; then
    [ -z "$remote$saved" ] || fail 'Registro Tart órfão.'
    release_for osx arm64 tar.gz
    mac 'umask 077
      mkdir ~/actions-runner; cd ~/actions-runner
      curl -fsSL --proto "=https" --proto-redir "=https" --retry 3 "https://github.com/actions/runner/releases/download/$1/actions-runner-osx-arm64-${1#v}.tar.gz" -o runner.tar.gz
      echo "$2  runner.tar.gz" | shasum -a 256 -c -
      tar -xzf runner.tar.gz; rm runner.tar.gz' _ "$version" "${sha#sha256:}"
    token | tart exec -i "$machine" /bin/bash -ec '
      cd ~/actions-runner
      read -r ACTIONS_RUNNER_INPUT_TOKEN
      test -n "$ACTIONS_RUNNER_INPUT_TOKEN"
      export ACTIONS_RUNNER_INPUT_TOKEN
      exec ./config.sh --unattended --url "$1" --name "$2" --labels "$3" --work _work' \
      _ "https://github.com/$repo" "$runner_name" "$label"
  fi
  macos_identity
  if [ "$state" != new ]; then reconcile; fi
  confirm_remote
  save
  mac 'cd ~/actions-runner
    if [ ! -s .service ]; then ./svc.sh install; fi
    plist=$(cat .service)
    name=$(plutil -extract Label raw "$plist")
    launchctl print "gui/$(id -u)/$name" >/dev/null 2>&1 || launchctl bootstrap "gui/$(id -u)" "$plist"'
}

macos_service() {
  unit=$(mac 'cd ~/actions-runner; plutil -extract Label raw "$(cat .service)"')
  [[ "$unit" =~ ^actions\.runner\.[a-zA-Z0-9_.-]+$ ]] || fail 'LaunchAgent inesperado.'
  service=$(mac 'if launchctl print "gui/$(id -u)/$1" | grep -q "state = running"; then echo active; else echo inactive; fi' _ "$unit")
}
macos_logs() { mac 'tail -n 40 "$HOME/Library/Logs/$1/"*.log' _ "$unit"; }
