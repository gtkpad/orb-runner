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

# Constrói sem contexto local. O Node interno executa actions, o npm do job vem de setup-node.
docker_build() {
  image_id=$({
    printf 'FROM %s\n' "$docker_image"
    cat <<'DOCKERFILE'
USER root
RUN set -eu; \
    apt-get --error-on=any update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends --only-upgrade libc6 libc-bin; \
    dpkg --compare-versions "$(dpkg-query -W -f='${Version}' libc6)" ge 2.39-0ubuntu8.13; \
    dpkg --compare-versions "$(dpkg-query -W -f='${Version}' libc-bin)" ge 2.39-0ubuntu8.13; \
    rm -rf /var/lib/apt/lists/* /usr/bin/containerd /usr/bin/containerd-shim-runc-v2 /usr/bin/ctr /usr/bin/runc \
      /usr/bin/docker /usr/bin/docker-init /usr/bin/docker-proxy /usr/bin/dockerd /usr/local/lib/docker/cli-plugins/docker-buildx \
      /home/runner/externals/node24/lib/node_modules/npm /home/runner/externals/node24/bin/npm /home/runner/externals/node24/bin/npx
USER 1001:1001
DOCKERFILE
  } | engine build --quiet --no-cache -)
  [[ "$image_id" =~ ^sha256:[0-9a-f]{64}$ ]] || fail 'Build sem ID de imagem válido.'
}

docker_power() {
  local listing
  docker_check
  listing=$(engine ps -a --no-trunc --filter "name=^/$machine$" --format '{{.ID}}')
  if [ -z "$listing" ]; then power=absent; return; fi
  [[ "$listing" =~ ^[0-9a-f]{64}$ && "$listing" = "$instance" ]] || fail 'Container desconhecido ou substituído.'
  if [ "$image_id" = legacy ]; then
    echo "Aviso: $repo ainda usa a imagem original. Confira o guia de migração do container." >&2
  fi
  docker_verify
}

docker_verify() {
  power=$(engine container inspect "$instance" | jq -er --arg base "$docker_image" --arg image "$image_id" --arg name "/$machine" \
    --arg repo "$owner_id/$repo_id" '
    .[0] | select(.Name==$name and
      (if $image=="legacy" then .Config.Image==$base else .Image==$image and .Config.Image==$image end)
      and .Config.User=="1001:1001"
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
    docker_build
    instance=$(engine create --name "$machine" --label "runnerbay.repo=$owner_id/$repo_id" \
      --user 1001:1001 --cap-drop ALL --security-opt no-new-privileges --network bridge --ipc private \
      --env ACTIONS_RUNNER_HOOK_JOB_STARTED=/home/runner/clean.sh \
      --cpus 2 --memory 4g --pids-limit 512 --restart unless-stopped --entrypoint /bin/bash \
      "$image_id" -ec 'umask 077; until test -f .runnerbay-ready; do sleep 1; done; exec ./run.sh')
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
