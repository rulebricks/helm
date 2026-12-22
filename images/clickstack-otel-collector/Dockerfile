# check=skip=InvalidDefaultArgInFrom
# Both collector workloads mount their own config and directly run
# /otelcontribcol. The ClickHouse hook runs migrate against the matching
# upstream seed SQL. No OpAMP supervisor, standalone goose or gomplate is used.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS upstream
FROM ${RUNTIME_IMAGE}
COPY --from=upstream /otelcontribcol /otelcontribcol
COPY --from=upstream /usr/local/bin/migrate /usr/local/bin/migrate
COPY --from=upstream /etc/otel/schema /etc/otel/schema
USER 10001:10001
EXPOSE 4317 4318 13133
ENTRYPOINT ["/otelcontribcol"]
