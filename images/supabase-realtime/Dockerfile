# check=skip=InvalidDefaultArgInFrom
# Keep the deployed Realtime schema. Later releases change replication
# grants and the subscription key used by older clients on rollback.
# Refresh the affected Hex packages on the existing Erlang/OTP build.
# awscli/curl are not installed: run.sh only uses them in AWS-ECS-only paths
# the chart never enables.
# Build and runtime images and dependency pins come from images/manifest.yaml.

ARG BUILDER_IMAGE
ARG BASE_IMAGE

# pg-delta CLI, mirrors upstream's pgdelta-builder stage.
FROM ${BASE_IMAGE} AS pgdelta-builder
ARG PG_DELTA_COMMIT
ARG BUN_VERSION

RUN set -eux; \
    apt-get update -y; \
    apt-get install -y --no-install-recommends curl ca-certificates unzip xz-utils; \
    curl -fsSL https://bun.sh/install | bash -s "bun-v${BUN_VERSION}"; \
    export PATH="/root/.bun/bin:${PATH}"; \
    mkdir -p /build && cd /build; \
    curl -fsSL "https://github.com/supabase/pg-toolbelt/archive/${PG_DELTA_COMMIT}.tar.gz" \
      | tar xz --strip-components=1; \
    bun install --frozen-lockfile --ignore-scripts; \
    cd /build/packages/pg-delta; \
    bun build --compile src/cli/bin/cli.ts --outfile /tmp/pgdelta; \
    /tmp/pgdelta --help > /dev/null; \
    xz -9 -e -T0 -c /tmp/pgdelta > /tmp/pgdelta.xz; \
    cd / && find build -path '*/@libpg-query/parser/wasm/libpg-query.wasm' \
      | tar -czf /tmp/libpg-query.tar.gz -T -; \
    printf '%s\n' \
      '#!/bin/sh' \
      'set -e' \
      'BIN=/app/.pgdelta-cache/pgdelta' \
      'if [ ! -x "$BIN" ]; then' \
      '  mkdir -p "$(dirname "$BIN")"' \
      '  xz -dcT0 /usr/local/share/pgdelta/pgdelta.xz > "$BIN"' \
      '  chmod +x "$BIN"' \
      'fi' \
      'exec "$BIN" "$@"' \
      > /tmp/pgdelta-wrapper; \
    chmod +x /tmp/pgdelta-wrapper; \
    rm -rf /tmp/pgdelta /build /root/.bun /var/lib/apt/lists/*

# Elixir release, mirrors upstream's builder stage.
FROM ${BUILDER_IMAGE} AS builder

ARG UPSTREAM_REF
ARG NODE_MAJOR
ARG DB_CONNECTION_VERSION

ENV MIX_ENV="prod"

RUN set -uex; \
    apt-get update -y; \
    apt-get install -y --no-install-recommends \
      build-essential git curl ca-certificates gnupg; \
    mkdir -p /etc/apt/keyrings; \
    curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
      | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg; \
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR:?required}.x nodistro main" \
      > /etc/apt/sources.list.d/nodesource.list; \
    apt-get -qy update; \
    apt-get -qy install nodejs; \
    apt-get clean

WORKDIR /app
ADD https://github.com/supabase/realtime/archive/${UPSTREAM_REF}.tar.gz /tmp/src.tar.gz
RUN tar -xzf /tmp/src.tar.gz --strip-components=1 && rm /tmp/src.tar.gz

# Backport self-hosted tenant TLS from upstream. The old seed hardcodes
# plaintext even when DB_SSL=true. Keep the existing subscription schema.
# Use the fixed db_connection release instead of the old master snapshot.
RUN sed -i 's/"ssl_enforced" => false/"ssl_enforced" => System.get_env("DB_SSL") == "true"/' priv/repo/seeds.exs && \
    grep -q 'ssl_enforced.*DB_SSL' priv/repo/seeds.exs && \
    sed -i 's|{:db_connection, github: "elixir-ecto/db_connection", branch: "master",|{:db_connection, "'"${DB_CONNECTION_VERSION:?required}"'",|' mix.exs && \
    grep -Fq ':db_connection, "'"${DB_CONNECTION_VERSION:?required}"'"' mix.exs

# Keep BEAM compilation reliable under buildx emulation. Build step only.
RUN export ERL_FLAGS="+S 2:2 +JMsingle true" && mix local.hex --force && \
    mix local.rebar --force && \
    mix deps.get --only $MIX_ENV && \
    mix deps.update --only $MIX_ENV cowboy cowlib ecto ecto_sql jose mint nimble_zta ssl_verify_fun && \
    mix deps.compile && \
    cd assets && npm install && cd .. && \
    mix assets.deploy && \
    mix compile && \
    mix release

# gen_rpc ships test keys in its release. Realtime takes any RPC TLS keys
# from explicit runtime paths. Remove fixtures before the runtime COPY.
RUN set -eu; \
    cd /app/_build/prod/rel/realtime; \
    set -- lib/gen_rpc-*/priv/ssl; \
    test "$#" -eq 1; \
    rm "$1/ca.key.pem" "$1/gen_rpc_master@127.0.0.1.key.pem" "$1/gen_rpc_slave@127.0.0.1.key.pem"; \
    remaining="$(find . -name '*.key.pem' -print -quit)"; \
    test -z "$remaining" || { echo 'Unexpected private key in Realtime release' >&2; exit 1; }

# Runtime, mirrors upstream's runner stage (libncurses6: trixie ships no 5).
FROM ${BASE_IMAGE}
ARG SLOT_NAME_SUFFIX

ENV SLOT_NAME_SUFFIX="${SLOT_NAME_SUFFIX}" \
    LANG="en_US.UTF-8" \
    LANGUAGE="en_US:en" \
    LC_ALL="en_US.UTF-8" \
    MIX_ENV="prod" \
    ECTO_IPV6="true" \
    ERL_AFLAGS="-proto_dist inet6_tcp"

RUN apt-get update -y && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends \
      libstdc++6 openssl libncurses6 locales iptables sudo tini jq xz-utils && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

COPY --from=pgdelta-builder /tmp/pgdelta.xz /usr/local/share/pgdelta/pgdelta.xz
COPY --from=pgdelta-builder /tmp/pgdelta-wrapper /usr/local/bin/pgdelta
COPY --from=pgdelta-builder /tmp/libpg-query.tar.gz /tmp/libpg-query.tar.gz
RUN tar -C / -xzf /tmp/libpg-query.tar.gz && rm /tmp/libpg-query.tar.gz

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

WORKDIR "/app"

RUN chown nobody /app && mkdir -p /app/.pgdelta-cache && chown nobody /app/.pgdelta-cache

COPY --from=builder --chown=nobody:root /app/_build/prod/rel/realtime ./
COPY --from=builder --chown=nobody:root /app/run.sh run.sh

ENTRYPOINT ["/usr/bin/tini", "-s", "-g", "--", "/app/run.sh"]
CMD ["/app/bin/server"]
