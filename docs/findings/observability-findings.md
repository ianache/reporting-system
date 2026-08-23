# Observability findings

- `TraceIdFilter` creates or propagates `X-Trace-Id` and returns it in the
  response header while placing it in MDC for logs.
- `POST /api/v1/semantic/query` records Prometheus counters and timers with
  `dataset`, `tenant_id`, `query_hash` and `status` labels.
- `/actuator/health` returned `UP` and `/actuator/prometheus` exposed JVM
  metrics in a running-service verification.
- Cube/Trino latency and `trino_query_id` are not yet propagated into the
  reporting-service metrics. Full OpenTelemetry/Tempo/Grafana provisioning is
  still a follow-up beyond this lightweight PoC instrumentation. Prometheus
  and Grafana provisioning is now present under `observability/`; the
  reporting-service scrape target requires the service to be running on the
  host at port 8090.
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
- A direct Cube load response was inspected: it exposes `dataSource`, `dbType`,
  `extDbType`, `external` and refresh metadata, but no query identifier in
  headers or payload. `trino_query_id` is therefore retained as an explicit
  integration gap. `HttpCubeClient` now captures `X-Trino-Query-Id`,
  `X-Query-Id` or equivalent payload fields when a future Cube/provider
  exposes them, tagging the active span and recording
  `trino_query_id.available`; the current response records availability as
  false without fabricating a correlation ID.
