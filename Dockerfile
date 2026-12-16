# syntax=docker/dockerfile:1
ARG ZAMMAD_IMAGE=ghcr.io/zammad/zammad:7.3.1-0033
ARG NODE_VERSION=24

FROM docker.io/library/ruby:3.4-slim AS package
WORKDIR /src
COPY AssetManagement.szpm ./
COPY app app
COPY config config
COPY db db
COPY script/build_zpm.rb script/build_zpm.rb
RUN ruby script/build_zpm.rb

FROM docker.io/library/node:${NODE_VERSION}-trixie-slim AS node
RUN npm -g install corepack

FROM ${ZAMMAD_IMAGE} AS build
COPY --from=node /usr/local/bin/node /tmp/node/bin/node
COPY --from=node /usr/local/lib/node_modules/corepack /tmp/node/lib/node_modules/corepack
COPY --chown=1000:1000 --from=package /src/dist/ /opt/zammad/packages/install/
ENV PATH="/tmp/node/bin:${PATH}" \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0
# The new (Vite) UI is built again, with the Vue pages of the package: its sources are part of the
#   image, only node_modules has to be installed for the build.
RUN ruby script/build/unpack_addon_packages.rb && \
    node /tmp/node/lib/node_modules/corepack/dist/corepack.js pnpm install --frozen-lockfile && \
    touch db/schema.rb && \
    RAILS_LOG_TO_STDOUT= ZAMMAD_SAFE_MODE=1 DATABASE_URL=postgresql://zammad:/zammad bundle exec rake assets:precompile && \
    version=$(ruby -rjson -e 'print JSON.parse(File.read(Dir["packages/install/AssetManagement-*.zpm"].first))["version"]') && \
    echo "$(tr -d '\n' < VERSION | sed 's/\.docker$//').am${version}.docker" > VERSION

FROM ${ZAMMAD_IMAGE}
COPY --chown=1000:1000 --from=build /opt/zammad/app /opt/zammad/app
COPY --chown=1000:1000 --from=build /opt/zammad/config /opt/zammad/config
COPY --chown=1000:1000 --from=build /opt/zammad/db /opt/zammad/db
COPY --chown=1000:1000 --from=build /opt/zammad/packages /opt/zammad/packages
COPY --chown=1000:1000 --from=build /opt/zammad/public/assets /opt/zammad/public/assets
COPY --chown=1000:1000 --from=build /opt/zammad/VERSION /opt/zammad/VERSION
