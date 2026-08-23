package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.cube.StorageUnavailableException;
import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeFormatterBuilder;
import java.time.temporal.ChronoField;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class HotQueryClient {
    private static final Duration DEFAULT_MAX_AGE = Duration.ofSeconds(300);
    private static final DateTimeFormatter CLICKHOUSE_TIMESTAMP = new DateTimeFormatterBuilder()
            .appendPattern("yyyy-MM-dd HH:mm:ss")
            .optionalStart()
            .appendFraction(ChronoField.NANO_OF_SECOND, 0, 9, true)
            .optionalEnd()
            .toFormatter();

    private final String baseUrl;
    private final String user;
    private final String password;
    private final Duration maxAge;
    private final HttpClient httpClient = HttpClient.newHttpClient();
    private final ObjectMapper objectMapper = new ObjectMapper();

    public HotQueryClient(String baseUrl, String user, String password) {
        this(baseUrl, user, password, DEFAULT_MAX_AGE);
    }

    public HotQueryClient(String baseUrl, String user, String password, Duration maxAge) {
        this.baseUrl = baseUrl.replaceAll("/$", "");
        this.user = user;
        this.password = password;
        this.maxAge = maxAge;
    }

    public List<Map<String, Object>> averageSpeedByUnit(ReportingSecurityContext context) {
        return averageSpeedByUnitResult(context).rows();
    }

    public HotQueryResult averageSpeedByUnitResult(ReportingSecurityContext context) {
        var tenant = context.tenantId().replace("'", "''");
        var rowsSql = "SELECT tenant_id, unit_id, avg(speed) AS avg_speed " +
                "FROM hot.recent_location_events WHERE tenant_id = '" + tenant + "' " +
                "GROUP BY tenant_id, unit_id FORMAT JSON";
        var latestEventSql = "SELECT formatDateTime(maxOrNull(event_time), '%FT%T.%fZ', 'UTC') AS latest_event_at " +
                "FROM hot.recent_location_events WHERE tenant_id = '" + tenant + "' FORMAT JSON";
        try {
            var rows = parseRows(query(rowsSql));
            var latestEventAt = parseLatestEventAt(query(latestEventSql));
            var observedAt = Instant.now();
            return new HotQueryResult(rows, observedAt, latestEventAt, classify(latestEventAt, observedAt));
        } catch (StorageUnavailableException exception) {
            throw exception;
        } catch (IOException exception) {
            throw new StorageUnavailableException("HOT store is unavailable", exception);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new StorageUnavailableException("HOT request was interrupted", exception);
        }
    }

    private String query(String sql) throws IOException, InterruptedException {
        var request = HttpRequest.newBuilder(URI.create(baseUrl + "/?query=" +
                        URLEncoder.encode(sql, StandardCharsets.UTF_8)))
                .header("X-ClickHouse-User", user)
                .header("X-ClickHouse-Key", password)
                .timeout(Duration.ofSeconds(5))
                .GET()
                .build();
        var response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() / 100 != 2) {
            throw new StorageUnavailableException("HOT store returned HTTP " + response.statusCode(), null);
        }
        return response.body();
    }

    private List<Map<String, Object>> parseRows(String body) throws IOException {
        var rows = new ArrayList<Map<String, Object>>();
        JsonNode data = objectMapper.readTree(body).path("data");
        data.forEach(row -> {
            var mapped = new LinkedHashMap<String, Object>();
            mapped.put("tenant.id", row.path("tenant_id").asText());
            mapped.put("unit.id", row.path("unit_id").asText());
            mapped.put("speed.average", row.path("avg_speed").asDouble());
            rows.add(mapped);
        });
        return List.copyOf(rows);
    }

    private Instant parseLatestEventAt(String body) throws IOException {
        var data = objectMapper.readTree(body).path("data");
        if (!data.isArray() || data.isEmpty() || data.get(0).path("latest_event_at").isNull()) {
            return null;
        }
        var timestamp = data.get(0).path("latest_event_at").asText();
        if (timestamp.isBlank()) {
            return null;
        }
        try {
            return Instant.parse(timestamp);
        } catch (RuntimeException ignored) {
            try {
                return LocalDateTime.parse(timestamp, CLICKHOUSE_TIMESTAMP).toInstant(ZoneOffset.UTC);
            } catch (RuntimeException exception) {
                throw new StorageUnavailableException("HOT store returned malformed latest event time", exception);
            }
        }
    }

    private HotQueryResult.Consistency classify(Instant latestEventAt, Instant observedAt) {
        if (latestEventAt == null) {
            return HotQueryResult.Consistency.UNAVAILABLE;
        }
        return latestEventAt.isBefore(observedAt.minus(maxAge))
                ? HotQueryResult.Consistency.STALE
                : HotQueryResult.Consistency.CURRENT;
    }
}
