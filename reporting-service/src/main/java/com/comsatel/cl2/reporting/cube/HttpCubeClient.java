package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.comsatel.cl2.reporting.security.CubeSecurityContextMapper;
import com.comsatel.cl2.reporting.semantic.SemanticResult;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.Duration;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;

public final class HttpCubeClient implements CubeClient {
    private final String baseUrl;
    private final String apiSecret;
    private final HttpClient httpClient;
    private final ObjectMapper objectMapper;
    private final CubeSecurityContextMapper securityContextMapper;
    private final Duration requestTimeout;
    private final Tracer tracer;
    private final MeterRegistry meterRegistry;
    private static final int MAX_ATTEMPTS = 3;

    public HttpCubeClient(String baseUrl, String apiSecret) {
        this(baseUrl, apiSecret, null, null);
    }

    public HttpCubeClient(String baseUrl, String apiSecret, Tracer tracer) {
        this(baseUrl, apiSecret, tracer, null);
    }

    public HttpCubeClient(String baseUrl, String apiSecret, Tracer tracer, MeterRegistry meterRegistry) {
        this.baseUrl = baseUrl.replaceAll("/$", "");
        this.apiSecret = apiSecret;
        this.tracer = tracer;
        this.meterRegistry = meterRegistry;
        this.httpClient = HttpClient.newHttpClient();
        this.objectMapper = new ObjectMapper();
        this.securityContextMapper = new CubeSecurityContextMapper();
        this.requestTimeout = Duration.ofSeconds(15);
    }

    @Override
    public SemanticResult execute(CubeQuery query, ReportingSecurityContext securityContext) {
        try {
            var queryJson = objectMapper.writeValueAsString(query);
            var uri = URI.create(baseUrl + "/cubejs-api/v1/load?query=" +
                    URLEncoder.encode(queryJson, StandardCharsets.UTF_8));
            var request = HttpRequest.newBuilder(uri)
                    .header("Authorization", tokenFor(securityContext))
                    .timeout(requestTimeout)
                    .GET()
                    .build();
            var response = sendWithRetry(request);
            tagQueryCorrelation(response);
            if (response.statusCode() >= 500) {
                if (looksLikeStorageFailure(response.body())) {
                    throw new StorageUnavailableException("Storage/catalog is unavailable", null);
                }
                throw new QueryEngineUnavailableException("Cube returned HTTP " + response.statusCode(), null);
            }
            if (response.statusCode() / 100 != 2) {
                throw new IllegalStateException("Cube request failed with HTTP " + response.statusCode() + ": " + response.body());
            }
            return toSemanticResult(objectMapper.readTree(response.body()));
        } catch (HttpTimeoutException e) {
            throw new QueryTimeoutException("Cube query exceeded the client timeout", e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new QueryEngineUnavailableException("Cube request was interrupted", e);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Cube response could not be parsed", e);
        } catch (QueryEngineUnavailableException e) {
            throw e;
        } catch (StorageUnavailableException | QueryTimeoutException e) {
            throw e;
        } catch (Exception e) {
            throw new QueryEngineUnavailableException("Cube request could not be executed", e);
        }
    }

    private HttpResponse<String> sendWithRetry(HttpRequest request)
            throws IOException, InterruptedException {
        IOException last = null;
        for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
            try {
                return httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            } catch (HttpTimeoutException timeout) {
                throw timeout;
            } catch (IOException failure) {
                last = failure;
                if (attempt < MAX_ATTEMPTS) Thread.sleep(attempt * 100L);
            }
        }
        throw last;
    }

    private boolean looksLikeStorageFailure(String body) {
        var normalized = body == null ? "" : body.toLowerCase(java.util.Locale.ROOT);
        return normalized.contains("s3") || normalized.contains("iceberg") ||
                normalized.contains("minio") || normalized.contains("access denied");
    }

    private void tagQueryCorrelation(HttpResponse<String> response) {
        var queryId = firstHeader(response, "X-Trino-Query-Id", "X-Query-Id", "X-Cube-Query-Id");
        if (queryId == null || queryId.isBlank()) {
            queryId = queryIdFromBody(response.body());
        }
        var available = queryId != null && !queryId.isBlank();
        if (tracer != null) {
            Span span = tracer.currentSpan();
            if (span != null) {
                if (available) {
                    span.tag("trino_query_id", queryId);
                }
                span.tag("trino_query_id.available", Boolean.toString(available));
            }
        }
        if (meterRegistry != null) {
            meterRegistry.counter("reporting_cube_query_correlation_total", "available", Boolean.toString(available)).increment();
        }
    }

    private String firstHeader(HttpResponse<String> response, String... names) {
        for (String name : names) {
            var value = response.headers().firstValue(name).orElse(null);
            if (value != null && !value.isBlank()) return value;
        }
        return null;
    }

    private String queryIdFromBody(String body) {
        if (body == null || body.isBlank()) return null;
        try {
            var root = objectMapper.readTree(body);
            for (String name : List.of("trino_query_id", "trinoQueryId", "query_id", "queryId")) {
                var value = root.path(name);
                if (!value.isMissingNode() && !value.isNull() && !value.asText().isBlank()) return value.asText();
            }
        } catch (JsonProcessingException ignored) {
            // The normal response parser will report malformed JSON below.
        }
        return null;
    }

    private SemanticResult toSemanticResult(JsonNode response) {
        var mappedRows = new java.util.ArrayList<Map<String, Object>>();
        response.path("data").forEach(row -> {
            var mapped = new java.util.LinkedHashMap<String, Object>();
            row.fields().forEachRemaining(field -> {
                var canonical = toCanonical(field.getKey());
                mapped.put(canonical, scalar(canonical, field.getValue()));
            });
            mappedRows.add(mapped);
        });
        var columns = mappedRows.isEmpty() ? List.<String>of() : List.copyOf(mappedRows.getFirst().keySet());
        return new SemanticResult(columns, mappedRows);
    }

    private Object scalar(String canonicalName, JsonNode node) {
        if (node.isNumber()) {
            return node.numberValue();
        }
        if (canonicalName.endsWith(".count") || canonicalName.equals("idle.total")) {
            return Long.valueOf(node.asText());
        }
        if (canonicalName.endsWith(".total") || canonicalName.equals("speed.maximum")
                || canonicalName.equals("speed.average")) {
            return Double.valueOf(node.asText());
        }
        return node.asText();
    }

    private String toCanonical(String cubeMember) {
        return switch (cubeMember) {
            case "unit_daily_activity.unit_id" -> "unit.id";
            case "unit_daily_activity.tenant_id" -> "tenant.id";
            case "unit_daily_activity.customer_id" -> "customer.id";
            case "unit_daily_activity.total_distance" -> "distance.total";
            case "unit_daily_activity.max_speed" -> "speed.maximum";
            case "unit_daily_activity.avg_speed" -> "speed.average";
            case "unit_daily_activity.idle_seconds" -> "idle.total";
            case "unit_daily_activity.event_count" -> "event.count";
            case "unit_daily_activity.activity_date" -> "calendar.day";
            case "trip_summary.trip_count" -> "trip.count";
            case "alert_daily_summary.alert_count" -> "alert.count";
            case "alert_summary.alert_count" -> "alert.count";
            case "alert_summary.alert_type" -> "alert.type";
            default -> cubeMember;
        };
    }

    private String tokenFor(ReportingSecurityContext context) {
        var header = base64Url("{\"alg\":\"HS256\",\"typ\":\"JWT\"}".getBytes(StandardCharsets.UTF_8));
        var now = Instant.now().getEpochSecond();
        var claims = new java.util.LinkedHashMap<>(securityContextMapper.toClaims(context));
        claims.put("iat", now);
        claims.put("exp", now + 3600);
        try {
            var payload = base64Url(objectMapper.writeValueAsBytes(claims));
            return sign(header, payload);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Could not serialize Cube security context", e);
        }
    }

    private String sign(String header, String payload) {
        var unsigned = header + "." + payload;
        try {
            var mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(apiSecret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            return unsigned + "." + base64Url(mac.doFinal(unsigned.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException("Could not sign Cube token", e);
        }
    }

    private String base64Url(byte[] value) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(value);
    }
}
