FROM clickhouse/clickhouse-server:25.12.5 AS clickhouse

FROM signoz/signoz-standalone:v0.0.4

COPY --from=clickhouse /usr/bin/clickhouse /usr/bin/clickhouse
RUN clickhouse-server --version | grep -F '25.12.5.'
