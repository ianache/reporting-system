# Observability findings

- `TraceIdFilter` creates or propagates `X-Trace-Id` and returns it in the
  response header while placing it in MDC for logs.
- `POST /api/v1/semantic/query` records Prometheus counters and timers with
  `dataset`, `tenant_id`, `query_hash` and `status` labels.
- `/actuator/health` returned `UP` and `/actuator/prometheus` exposed JVM
  metrics in a running-service verification.
- Prometheus and Grafana provisioning is present under `observability/` and is
  projected by the Kubernetes observability package. Compose Prometheus uses
  the concrete supported host-gateway target `host.docker.internal:8090`;
  Prometheus configuration does not attempt unsupported shell interpolation.
- Micrometer Tracing with the OpenTelemetry bridge and OTLP exporter is now
  configured, and Tempo is provisioned on ports 4317/4318. The remaining
  verification was attempted with a real Keycloak-authenticated semantic
  request. The service generated spans, but the OTLP HTTP exporter received
  EOF from Tempo and Tempo search returned zero traces. This remains an
  configuration now uses Spring Boot 3.5's `management.opentelemetry.tracing`
  property namespace. A real Keycloak-authenticated semantic request produced
  HTTP 200 and Tempo search returned one trace. `trino_query_id` still requires
  Cube/Trino correlation support; the reporting span now carries
  `semantic.dataset`, `tenant_id`, `query_hash` and `cube.provider` attributes.
- `HttpCubeClientObservabilityTest` verifies three in-process Cube response
  shapes: `X-Trino-Query-Id`, JSON `queryId`, and a response with no ID. The
  first two tag the active span with `trino_query_id` and
  `trino_query_id.available=true`; the third records only
  `trino_query_id.available=false`. Each response increments
  `reporting_cube_query_correlation_total` with its `available` label when a
  meter registry is configured.
- A direct Cube load response was inspected: it exposes `dataSource`, `dbType`,
  `extDbType`, `external` and refresh metadata, but no query identifier in
  headers or payload. The current Cube image therefore has no real downstream
  query ID available; the reporting service records the explicit unavailable
  state and never fabricates a correlation ID.
- The refresh dashboard panel is backed by
  `reporting_preaggregation_refresh_last_success`, emitted only after the
  refresh workflow reaches `done` or records a refresh failure. All configured
  tenants are attempted before the script returns a nonzero aggregate status. The metric
  is pushed to the local Pushgateway at `http://localhost:9091` by default;
  `REFRESH_METRICS_PUSHGATEWAY_URL` overrides that endpoint. Prometheus
  scrapes it as `refresh-metrics`. Cube availability remains a separate
  `up{job="cube"}` panel. Reporting-service CPU and heap panels use
  Micrometer's `process_cpu_usage` and `jvm_memory_used_bytes`.
