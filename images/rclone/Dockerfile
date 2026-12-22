# check=skip=InvalidDefaultArgInFrom
# The backup job runs copy, delete and rmdirs in a single /bin/sh script.
# The hardened rclone binary is static, but its runtime has no shell.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS rclone
FROM ${RUNTIME_IMAGE}
COPY --from=rclone /usr/local/bin/rclone /usr/local/bin/rclone
ENV XDG_CONFIG_HOME=/config
WORKDIR /data
ENTRYPOINT ["/usr/local/bin/rclone"]
