#!/usr/bin/env bash
set -euo pipefail
export MSYS_NO_PATHCONV=1

PROJECT="${COMPOSE_PROJECT:-zammad-local}"
ROOT="$(cd "$(dirname "$0")/.." && (pwd -W 2>/dev/null || pwd))"
RAILS="${PROJECT}-zammad-railsserver-1"
CONTAINERS=("${RAILS}" "${PROJECT}-zammad-scheduler-1" "${PROJECT}-zammad-websocket-1")

for container in "${CONTAINERS[@]}"; do
  for dir in app config db; do
    docker cp "${ROOT}/${dir}/." "${container}:/opt/zammad/${dir}/"
  done
done

docker exec "${RAILS}" bundle exec rails r "Package::Migration.migrate('AssetManagement')"

if [[ "${1:-}" == "--assets" ]]; then
  "${ROOT}/script/dev_assets.sh"
elif [[ "${1:-}" == "--vite" ]]; then
  "${ROOT}/script/dev_assets.sh" --vite
fi

docker restart "${CONTAINERS[@]}"
docker restart "${PROJECT}-zammad-nginx-1"
