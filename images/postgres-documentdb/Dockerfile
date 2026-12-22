# check=skip=InvalidDefaultArgInFrom
# rulebricks/postgres-documentdb — FerretDB's postgres-documentdb plus an OS
# security patch layer and a gosu recompile (upstream's prebuilt gosu carries
# fixed Go stdlib CVEs). Keep the upstream entrypoint and extension set.
# All pins live in images/manifest.yaml (base plus GOSU_VERSION in args — the
# same gosu release upstream ships), injected as build args by
# scripts/images/build.sh. Bumps: images/README.md.

ARG BASE_IMAGE
ARG BUILDER_IMAGE=docker.io/library/golang:1.26.12-alpine

FROM --platform=$BUILDPLATFORM ${BUILDER_IMAGE} AS gosu-builder
ARG TARGETARCH
ARG GOSU_VERSION
WORKDIR /build
ADD https://github.com/tianon/gosu/archive/refs/tags/${GOSU_VERSION}.tar.gz /tmp/gosu.tar.gz
RUN tar -xzf /tmp/gosu.tar.gz --strip-components=1 && rm /tmp/gosu.tar.gz && \
    go mod tidy && \
    CGO_ENABLED=0 GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /out/gosu .

FROM ${BASE_IMAGE}

# The chart only runs the database. Development headers and Barman's cloud
# client pull in LLVM, Python and their toolchains on both architectures.
# Upgrade PostGIS explicitly. A plain upgrade leaves the library behind
# when libgeos changes names, breaking CREATE EXTENSION on an empty PVC.
RUN apt-get purge -y --auto-remove postgresql-server-dev-17 barman-cli-cloud && \
    apt-get update && \
    apt-get install -y --no-install-recommends postgresql-17-postgis-3 postgresql-17-postgis-3-scripts && \
    apt-get -y upgrade && \
    apt-get -y autoremove --purge && \
    test "$(dpkg-query -W -f='${Version}' postgresql-17-postgis-3)" = \
         "$(dpkg-query -W -f='${Version}' postgresql-17-postgis-3-scripts)" && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

COPY --from=gosu-builder /out/gosu /usr/local/bin/gosu
