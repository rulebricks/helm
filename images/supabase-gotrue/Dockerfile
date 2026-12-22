# check=skip=InvalidDefaultArgInFrom
# rulebricks/supabase-gotrue — Supabase Auth/GoTrue rebuilt from unmodified
# upstream source on a current Go toolchain (clears fixed Go module CVEs).
# All pins live in images/manifest.yaml (base/ref/tag), injected as build
# args by scripts/images/build.sh. Bumps: images/README.md.

ARG BASE_IMAGE
ARG BUILDER_IMAGE

# Cross-compiled from the build platform (no emulation): upstream's `make
# build` compiles four release binaries, which under QEMU takes the arm64 CI
# leg ~an hour; this builds just the shipped binary with upstream's exact
# flags (Makefile BUILD_CMD: -buildvcs=false + utilities.Version ldflag).
FROM --platform=$BUILDPLATFORM ${BUILDER_IMAGE} AS builder
ARG TARGETARCH

ARG UPSTREAM_REF
ARG UPSTREAM_VERSION

WORKDIR /build
ADD https://github.com/supabase/auth/archive/${UPSTREAM_REF}.tar.gz /build/src.tar.gz
RUN tar -xzf src.tar.gz --strip-components=1 && rm src.tar.gz

ENV CGO_ENABLED=0 GOOS=linux GOTOOLCHAIN=local
ARG CHI_VERSION
ARG GO_JOSE_VERSION
ARG X_CRYPTO_VERSION
ARG X_NET_VERSION
ARG GRPC_VERSION
RUN go get \
      "github.com/go-chi/chi/v5@${CHI_VERSION:?required}" \
      "github.com/go-jose/go-jose/v4@${GO_JOSE_VERSION:?required}" \
      "golang.org/x/crypto@${X_CRYPTO_VERSION:?required}" \
      "golang.org/x/net@${X_NET_VERSION:?required}" \
      "google.golang.org/grpc@${GRPC_VERSION:?required}" && \
    go mod tidy && \
    go mod verify && \
    GOARCH=${TARGETARCH} go build -mod=readonly -o auth -buildvcs=false \
      -ldflags "-X github.com/supabase/auth/internal/utilities.Version=v${UPSTREAM_VERSION#v}" .

# The hardened Alpine runtime includes the CA bundle. Preserve the user,
# migrations and gotrue alias used by existing configurations.
FROM ${BASE_IMAGE}
USER 0
RUN adduser -D -u 1000 supabase

COPY --from=builder /build/auth /usr/local/bin/auth
COPY --from=builder /build/migrations /usr/local/etc/auth/migrations/
RUN ln -s /usr/local/bin/auth /usr/local/bin/gotrue

ENV GOTRUE_DB_MIGRATIONS_PATH=/usr/local/etc/auth/migrations

USER supabase
CMD ["auth"]
