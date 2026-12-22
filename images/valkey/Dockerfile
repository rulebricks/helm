# check=skip=InvalidDefaultArgInFrom
# Keep the server and CLI from the same Valkey release. The chart passes
# server flags directly and runs as uid 65532 with an existing /data PVC.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS valkey
FROM ${RUNTIME_IMAGE}
RUN apk add --no-cache libgcc libssl3 ca-certificates && \
    mkdir -p /data && chown 65532:65532 /data
COPY --from=valkey /usr/local/bin/valkey-server /usr/local/bin/valkey-cli /usr/local/bin/
WORKDIR /data
USER 65532:65532
EXPOSE 6379
ENTRYPOINT ["valkey-server"]
