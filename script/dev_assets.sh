#!/usr/bin/env bash
set -euo pipefail
export MSYS_NO_PATHCONV=1

PROJECT="${COMPOSE_PROJECT:-zammad-local}"
RAILS="${PROJECT}-zammad-railsserver-1"
NGINX="${PROJECT}-zammad-nginx-1"
NODE_IMAGE="${NODE_IMAGE:-node:24-trixie-slim}"
VITE="${1:-}"

if ! docker exec "${RAILS}" test -d /tmp/node/lib/node_modules/corepack; then
  tmp="$(mktemp -d)"
  tmp="$(cygpath -m "${tmp}" 2>/dev/null || echo "${tmp}")"
  helper="$(docker create "${NODE_IMAGE}")"
  docker cp "${helper}:/usr/local/bin/node" "${tmp}/node"
  docker cp "${helper}:/usr/local/lib/node_modules/corepack" "${tmp}/corepack"
  docker rm "${helper}" > /dev/null
  docker exec "${RAILS}" mkdir -p /tmp/node/bin /tmp/node/lib/node_modules
  docker cp "${tmp}/node" "${RAILS}:/tmp/node/bin/node"
  docker cp "${tmp}/corepack" "${RAILS}:/tmp/node/lib/node_modules/corepack"
  rm -rf "${tmp}"
fi

skip_vite='VITE_RUBY_SKIP_ASSETS_PRECOMPILE_EXTENSION=true'
if [[ "${VITE}" == "--vite" ]]; then
  skip_vite=''
  docker exec "${RAILS}" sh -c 'cd /opt/zammad && test -d node_modules || COREPACK_ENABLE_DOWNLOAD_PROMPT=0 /tmp/node/bin/node /tmp/node/lib/node_modules/corepack/dist/corepack.js pnpm install --frozen-lockfile'
fi

docker exec "${RAILS}" touch /tmp/asset_marker
docker exec "${RAILS}" sh -c "cd /opt/zammad && PATH=/tmp/node/bin:\$PATH ZAMMAD_SAFE_MODE=1 ${skip_vite} bundle exec rake assets:precompile"
docker exec "${RAILS}" sh -c 'cd /opt/zammad && find public/assets -newer /tmp/asset_marker -type f | tar cf - -T -' \
  | docker exec -i "${NGINX}" tar xf - -C /opt/zammad
