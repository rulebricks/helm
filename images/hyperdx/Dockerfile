# check=skip=InvalidDefaultArgInFrom
ARG BASE_IMAGE
ARG BUILDER_IMAGE
FROM ${BASE_IMAGE} AS upstream
FROM ${BUILDER_IMAGE} AS deps
ARG CROSS_SPAWN_VERSION
ARG MONGODB_VERSION
# Keep Mongoose on its own driver. Patch only the direct 6.x dependency.
WORKDIR /fixes
RUN npm install --ignore-scripts --no-audit --no-fund --install-strategy=nested \
      "cross-spawn@${CROSS_SPAWN_VERSION}" "mongodb@${MONGODB_VERSION}"

# The standard HyperDX launcher starts multiple services via /bin/sh.
# DHI's minimal Node variant omits the shell. Remove build tools from the
# shell-enabled variant and keep upstream's nonroot uid and writable app.
FROM ${BUILDER_IMAGE}
RUN apk del npm yarn corepack git
WORKDIR /app
COPY --from=upstream --chown=node:node /etc/local/ /etc/local/
COPY --from=upstream --chown=node:node /app/ /app/
RUN rm -rf node_modules/cross-spawn node_modules/mongodb packages/app/node_modules/mongodb
COPY --from=deps --chown=node:node /fixes/node_modules/ /app/node_modules/
COPY --from=deps --chown=node:node /fixes/node_modules/mongodb/ /app/packages/app/node_modules/mongodb/
ARG HYPERDX_VERSION
ENV NODE_ENV=production CODE_VERSION=${HYPERDX_VERSION} \
    OTEL_RESOURCE_ATTRIBUTES=service.version=${HYPERDX_VERSION} OTEL_SERVICE_NAME=hdx-oss-app
USER node
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s CMD node -e "require('http').get('http://localhost:8000/health',r=>process.exit(r.statusCode===200?0:1)).on('error',()=>process.exit(1))"
ENTRYPOINT ["sh","/etc/local/entry.sh"]
