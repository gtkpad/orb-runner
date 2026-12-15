lock() {
  umask 077
  [ ! -L "$root" ] || fail 'Inventário é um link.'
  mkdir -p "$root"
  chmod 700 "$root"
  shlock -p "$$" -f "$root/lock" || fail 'Outra operação em execução.'
  trap 'rm -f "$root/lock"' EXIT
}

identity() {
  if [ "$shared" = 1 ]; then
    machine=gha-user-$owner_id; scope=owner-$owner_id
  else
    machine=gha-repo-$repo_id; scope=repo-$repo_id
  fi
  user=gha$repo_id; dir=/home/$user/actions-runner
  runner_name=orb-$repo_id; label=orbstack
  if [ "$os" != linux ]; then
    label=runnerbay-$os-arm64
    machine=runnerbay-$os-$repo_id
    runner_name=$machine
  fi
  file=$root/$os-$repo_id.json
}

save() {
  local tmp
  tmp=$(mktemp "$root/.entry.XXXXXXXX")
  jq -n --arg repo "$repo" --arg os "$os" --arg id "$repo_id" --arg owner "$owner_id" \
    --arg machine "$machine" --arg runner "$runner_id" --arg shared "$shared" \
    '{repo:$repo,os:$os,id:$id,owner:$owner,machine:$machine,runner:$runner,shared:$shared}' > "$tmp"
  mv -f "$tmp" "$file"
}

load() {
  local row expected
  row=$(jq -er '[.repo,.os,.id,.owner,.machine,.runner,.shared]|@tsv' "$1")
  IFS=$'\t' read -r repo os repo_id owner_id expected saved shared <<<"$row"
  [[ "$repo" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$ && "$os" =~ ^(linux|windows|macos)$ && "$repo_id" =~ ^[0-9]+$ && "$owner_id" =~ ^[0-9]+$ && "$saved" =~ ^[0-9]+$ && "$shared" =~ ^[01]$ ]] || fail "Inventário inválido: $1"
  identity
  [ "$machine" = "$expected" ] && [ "$file" = "$1" ] || fail 'Inventário inconsistente.'
  runner_id=$saved
}
