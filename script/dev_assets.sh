#!/usr/bin/env bash
set -euo pipefail
export MSYS_NO_PATHCONV=1

PROJECT="${COMPOSE_PROJECT:-zammad-local}"
RAILS="${PROJECT}-zammad-railsserver-1"
NGINX="${PROJECT}-zammad-nginx-1"
NODE_IMAGE="${NODE_IMAGE:-node:24-trixie-slim}"

if ! docker exec "${RAILS}" test -x /tmp/node/bin/node; then
  tmp="$(mktemp -d)"
  tmp="$(cygpath -m "${tmp}" 2>/dev/null || echo "${tmp}")"
  helper="$(docker create "${NODE_IMAGE}")"
  docker cp "${helper}:/usr/local/bin/node" "${tmp}/node"
  docker rm "${helper}" > /dev/null
  docker exec "${RAILS}" mkdir -p /tmp/node/bin
  docker cp "${tmp}/node" "${RAILS}:/tmp/node/bin/node"
  rm -rf "${tmp}"
fi

docker exec "${RAILS}" touch /tmp/asset_marker
docker exec "${RAILS}" sh -c 'cd /opt/zammad && PATH=/tmp/node/bin:$PATH ZAMMAD_SAFE_MODE=1 VITE_RUBY_SKIP_ASSETS_PRECOMPILE_EXTENSION=true bundle exec rake assets:precompile'
docker exec "${RAILS}" sh -c 'cd /opt/zammad && find public/assets -newer /tmp/asset_marker -type f | tar cf - -T -' \
  | docker exec -i "${NGINX}" tar xf - -C /opt/zammad
