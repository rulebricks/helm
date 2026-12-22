# check=skip=InvalidDefaultArgInFrom
# The managed Supabase job needs a shell, curl and the CLI. Install the
# platform-specific CLI at build time so the job never needs npm or its tar.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS builder
ARG SUPABASE_CLI_VERSION
RUN npm install --prefix /tools --ignore-scripts --no-audit --no-fund "supabase@${SUPABASE_CLI_VERSION}" && \
    cp /tools/node_modules/@supabase/cli-linux-*-musl/bin/supabase /supabase

FROM ${RUNTIME_IMAGE}
RUN apk add --no-cache curl libstdc++
COPY --from=builder --chmod=755 /supabase /usr/local/bin/supabase
ARG SUPABASE_CLI_VERSION
RUN test "$(supabase --version)" = "${SUPABASE_CLI_VERSION}"
