# check=skip=InvalidDefaultArgInFrom
# Upstream bundles its runtime dependencies under /usr/src/app. Keep the
# server and its SQL parser together, without shipping npm or a package manager.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS meta
ARG TINYPOOL_VERSION
# oxfmt pins its worker pool to 2.1.0. Override only that patch release.
# The other fixes fit upstream's declared dependency ranges.
RUN npm update --omit=dev --ignore-scripts --no-audit --no-fund fast-uri proxy-addr piscina && \
    npm install --prefix node_modules/oxfmt --omit=dev --ignore-scripts --no-audit --no-fund --save-exact "tinypool@${TINYPOOL_VERSION:?required}" && \
    npm ls --prefix node_modules/oxfmt "tinypool@${TINYPOOL_VERSION:?required}"

FROM ${RUNTIME_IMAGE}
WORKDIR /usr/src/app
COPY --from=meta /usr/src/app/ ./
ENV PG_META_PORT=8080
EXPOSE 8080
CMD ["node", "dist/server/server.js"]
