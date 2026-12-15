# Manifesto linux/arm64 do actions-runner 2.339.0.
docker_image=ghcr.io/actions/actions-runner@sha256:07b2e8de9e0a6a879578d0103012b6cea1317f765d92d9e163ab72efc25d9da4

engine() {
  docker --host "unix://$HOME/.orbstack/run/docker.sock" "$@"
}

docker_check() {
  [ "$(uname -m)" = arm64 ] || fail 'Container requer Apple Silicon.'
  [ "$(engine info --format '{{.OperatingSystem}} {{.Architecture}}')" = 'OrbStack aarch64' ] ||
    fail 'Docker ARM64 do OrbStack indisponível.'
}

docker_install() {
  start_orb
  docker_check
  engine image inspect "$docker_image" >/dev/null 2>&1 || engine pull "$docker_image"
}

docker_power() {
  local listing
  docker_check
  listing=$(engine ps -a --no-trunc --filter "name=^/$machine$" --format '{{.ID}}')
  if [ -z "$listing" ]; then power=absent; return; fi
  [[ "$listing" =~ ^[0-9a-f]{64}$ && "$listing" = "$instance" ]] || fail 'Container desconhecido ou substituído.'
  docker_verify
}

docker_verify() {
  power=$(engine container inspect "$instance" | jq -er --arg image "$docker_image" --arg name "/$machine" \
    --arg repo "$owner_id/$repo_id" '
    .[0] | select(.Name==$name and .Config.Image==$image and .Config.User=="1001:1001"
      and .Config.Labels["runnerbay.repo"]==$repo and .Mounts==[]
      and (.NetworkSettings.Networks|keys)==["bridge"]
      and (.HostConfig | .Privileged==false and .NetworkMode=="bridge"
        and .CapDrop==["ALL"] and (.CapAdd|length)==0 and (.Devices|length)==0
        and .SecurityOpt==["no-new-privileges"] and .PidMode=="" and .IpcMode=="private"
        and .NanoCpus==2000000000 and .Memory==4294967296 and .PidsLimit==512
        and .RestartPolicy.Name=="unless-stopped"))
    | if .State.Status=="running" then "running" elif .State.Status=="exited" or .State.Status=="created"
      then "stopped" else error("estado inesperado") end') || fail 'Container em estado ou configuração insegura.'
}

docker_prepare() {
  if [ "$power" = absent ]; then
    instance=$(engine create --name "$machine" --label "runnerbay.repo=$owner_id/$repo_id" \
      --user 1001:1001 --cap-drop ALL --security-opt no-new-privileges --network bridge --ipc private \
      --env ACTIONS_RUNNER_HOOK_JOB_STARTED=/home/runner/clean.sh \
      --cpus 2 --memory 4g --pids-limit 512 --restart unless-stopped --entrypoint /bin/bash \
      "$docker_image" -ec 'umask 077; until test -f .runnerbay-ready; do sleep 1; done; exec ./run.sh')
    [[ "$instance" =~ ^[0-9a-f]{64}$ ]] || fail 'ID de container inválido.'
    docker_verify
    engine start "$instance" >/dev/null
    engine exec -i "$instance" /bin/bash -ec 'umask 077; cat > clean.sh; chmod 700 clean.sh' <<'CLEAN'
#!/bin/bash
set -eu
[[ "$GITHUB_REPOSITORY" =~ ^[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+$ ]] || exit 1
name=${GITHUB_REPOSITORY#*/}
[ "$name" != . ] && [ "$name" != .. ] || exit 1
work=/home/runner/_work/$name/$name
cd -P "$work"
[ "$PWD" = "$work" ] || exit 1
/usr/bin/find . -xdev -mindepth 1 -delete
CLEAN
  elif [ "$power" = stopped ]; then
    docker_start
  fi
}

docker_identity() {
  runner_id=$(engine exec "$instance" jq -er --arg n "$runner_name" --arg url "https://github.com/$repo" \
    'select(.agentName==$n and .gitHubUrl==$url) | .agentId' .runner)
}

docker_register() {
  if [ -z "$saved" ]; then
    token | engine exec -i "$instance" /bin/bash -ec '
      umask 077
      read -r ACTIONS_RUNNER_INPUT_TOKEN
      export ACTIONS_RUNNER_INPUT_TOKEN
      exec ./config.sh --unattended --no-default-labels --url "$1" --name "$2" --labels "$3" --work _work' \
      _ "https://github.com/$repo" "$runner_name" "$label"
  fi
  docker_identity
  reconcile
  confirm_remote
  save
  engine exec "$instance" touch .runnerbay-ready
}

docker_start() {
  confirm_remote
  docker_verify
  engine start "$instance" >/dev/null
}
docker_stop() { engine stop "$instance" >/dev/null; }
docker_logs() { engine logs --tail 40 "$instance"; }
docker_service() {
  unit=$machine
  service=inactive
  if engine exec "$instance" /bin/bash -c '
    test -f .runnerbay-ready || exit 1
    for proc in /proc/[0-9]*/exe; do
      if [ "$proc" -ef /home/runner/bin/Runner.Listener ]; then exit 0; fi
    done
    exit 1'; then service=active; fi
}
