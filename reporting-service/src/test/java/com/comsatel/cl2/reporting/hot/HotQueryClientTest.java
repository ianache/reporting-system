package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.cube.StorageUnavailableException;
import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class HotQueryClientTest {
    private static final DateTimeFormatter CLICKHOUSE_MILLIS = DateTimeFormatter
            .ofPattern("yyyy-MM-dd HH:mm:ss.SSS")
            .withZone(ZoneOffset.UTC);
    private static final DateTimeFormatter CLICKHOUSE_LIMA_MILLIS = DateTimeFormatter
            .ofPattern("yyyy-MM-dd HH:mm:ss.SSS")
            .withZone(ZoneId.of("America/Lima"));

    private HttpServer server;
    private final List<String> queries = new ArrayList<>();

    @AfterEach
    void stopServer() {
        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void returnsCurrentRowsAndMillisecondPreciseFreshnessMetadata() throws Exception {
        var latest = Instant.now().minusSeconds(1).truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        startServer(exchange -> respondForQuery(exchange, latest, 200));

        var result = client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext());

        assertThat(result.rows()).isEqualTo(List.of(Map.of(
                "tenant.id", "TENANT-A", "unit.id", "A11", "speed.average", 40.25d)));
        assertThat(result.latestEventAt()).isEqualTo(latest);
        assertThat(result.consistency()).isEqualTo(HotQueryResult.Consistency.CURRENT);
        assertThat(result.observedAt()).isInstanceOf(Instant.class);
    }

    @Test
    void marksRowsStaleWhenLatestEventExceedsConfiguredMaximumAge() throws Exception {
        var latest = Instant.now().minusSeconds(301).truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        startServer(exchange -> respondForQuery(exchange, latest, 200));

        var result = client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext());

        assertThat(result.latestEventAt()).isEqualTo(latest);
        assertThat(result.consistency()).isEqualTo(HotQueryResult.Consistency.STALE);
    }

    @Test
    void marksMissingTenantDataUnavailableAndUsesNullableLatestEventAggregate() throws Exception {
        startServer(exchange -> {
            var query = query(exchange);
            if (query.contains("maxOrNull(event_time)")) {
                respond(exchange, 200, "{\"data\":[{\"latest_event_at\":null}]}");
            } else if (query.contains("max(event_time)")) {
                respond(exchange, 500, "non-nullable aggregate used");
            } else {
                respond(exchange, 200, "{\"data\":[]}");
            }
        });

        var result = client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext());

        assertThat(result.rows()).isEmpty();
        assertThat(result.latestEventAt()).isNull();
        assertThat(result.consistency()).isEqualTo(HotQueryResult.Consistency.UNAVAILABLE);
    }

    @Test
    void requestsUtcLatestEventRepresentationSoNonUtcClickHouseSessionsDoNotShiftFreshness() throws Exception {
        var latest = Instant.now().minusSeconds(30).truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        startServer(exchange -> {
            var query = query(exchange);
            if (query.contains("formatDateTime(maxOrNull(event_time), '%FT%T.%fZ', 'UTC') AS latest_event_at")) {
                respond(exchange, 200, "{\"data\":[{\"latest_event_at\":\"" + latest + "\"}]}");
            } else if (query.contains("maxOrNull(event_time)")) {
                respond(exchange, 200, "{\"data\":[{\"latest_event_at\":\"" + CLICKHOUSE_LIMA_MILLIS.format(latest) + "\"}]}");
            } else {
                respond(exchange, 200, rowsResponse());
            }
        });

        var result = client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext());

        assertThat(result.latestEventAt()).isEqualTo(latest);
        assertThat(result.consistency()).isEqualTo(HotQueryResult.Consistency.CURRENT);
    }

    @Test
    void rejectsMalformedLatestEventAsTypedStorageFailure() throws Exception {
        startServer(exchange -> {
            if (query(exchange).contains("maxOrNull(event_time)")) {
                respond(exchange, 200, "{\"data\":[{\"latest_event_at\":\"not-a-time\"}]}");
            } else {
                respond(exchange, 200, rowsResponse());
            }
        });

        assertThatThrownBy(() -> client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext()))
                .isInstanceOf(StorageUnavailableException.class)
                .hasMessageContaining("latest event time");
    }

    @Test
    void rejectsHotHttpFailuresAsTypedStorageFailure() throws Exception {
        startServer(exchange -> respond(exchange, 503, "unavailable"));

        assertThatThrownBy(() -> client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext()))
                .isInstanceOf(StorageUnavailableException.class)
                .hasMessageContaining("HTTP 503");
    }

    @Test
    void sendsOnlyTheTrustedTenantInEachClickHouseQuery() throws Exception {
        var latest = Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        startServer(exchange -> respondForQuery(exchange, latest, 200));

        client(Duration.ofSeconds(300)).averageSpeedByUnitResult(tenantContext());

        assertThat(queries).hasSize(2).allSatisfy(query -> {
            assertThat(query).contains("tenant_id = 'TENANT-A'");
            assertThat(query).doesNotContain("TENANT-B");
        });
    }

    @Test
    void compatibilityMethodDelegatesToTheFreshnessAwareQuery() throws Exception {
        var latest = Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        startServer(exchange -> respondForQuery(exchange, latest, 200));

        var rows = client(Duration.ofSeconds(300)).averageSpeedByUnit(tenantContext());

        assertThat(rows).isEqualTo(List.of(Map.of(
                "tenant.id", "TENANT-A", "unit.id", "A11", "speed.average", 40.25d)));
        assertThat(queries).hasSize(2);
    }

    private HotQueryClient client(Duration maxAge) {
        return new HotQueryClient("http://127.0.0.1:" + server.getAddress().getPort(), "test-user", "test-key", maxAge);
    }

    private ReportingSecurityContext tenantContext() {
        return new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());
    }

    private void startServer(ExchangeHandler handler) throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            handler.handle(exchange);
            exchange.close();
        });
        server.start();
    }

    private void respondForQuery(HttpExchange exchange, Instant latest, int status) throws IOException {
        if (query(exchange).contains("maxOrNull(event_time)")) {
            respond(exchange, status, "{\"data\":[{\"latest_event_at\":\"" + CLICKHOUSE_MILLIS.format(latest) + "\"}]}");
        } else {
            respond(exchange, status, rowsResponse());
        }
    }

    private String query(HttpExchange exchange) {
        var query = URLDecoder.decode(exchange.getRequestURI().getRawQuery(), StandardCharsets.UTF_8);
        queries.add(query);
        return query;
    }

    private String rowsResponse() {
        return "{\"data\":[{\"tenant_id\":\"TENANT-A\",\"unit_id\":\"A11\",\"avg_speed\":40.25}]}";
    }

    private void respond(HttpExchange exchange, int status, String body) throws IOException {
        var response = body.getBytes(StandardCharsets.UTF_8);
        exchange.sendResponseHeaders(status, response.length);
        exchange.getResponseBody().write(response);
    }

    @FunctionalInterface
    private interface ExchangeHandler {
        void handle(HttpExchange exchange) throws IOException;
    }
}
