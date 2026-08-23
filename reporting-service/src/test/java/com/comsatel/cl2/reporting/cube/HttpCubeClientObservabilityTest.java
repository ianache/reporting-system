package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.sun.net.httpserver.HttpServer;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import io.micrometer.tracing.Span;
import io.micrometer.tracing.Tracer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class HttpCubeClientObservabilityTest {
    private HttpServer server;

    @AfterEach
    void stopServer() {
        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void recordsHeaderQueryIdOnTheActiveSpanAndCorrelationMetric() throws Exception {
        var observability = observability();
        startServer(Map.of("X-Trino-Query-Id", "trino-header-42"), "{\"data\":[]}");

        client(observability).execute(query(), securityContext());

        verify(observability.span()).tag("trino_query_id", "trino-header-42");
        verify(observability.span()).tag("trino_query_id.available", "true");
        assertThat(observability.registry().get("reporting_cube_query_correlation_total")
                .tag("available", "true").counter().count()).isEqualTo(1.0);
    }

    @Test
    void recordsBodyQueryIdOnTheActiveSpanAndCorrelationMetric() throws Exception {
        var observability = observability();
        startServer(Map.of(), "{\"queryId\":\"trino-body-17\",\"data\":[]}");

        client(observability).execute(query(), securityContext());

        verify(observability.span()).tag("trino_query_id", "trino-body-17");
        verify(observability.span()).tag("trino_query_id.available", "true");
        assertThat(observability.registry().get("reporting_cube_query_correlation_total")
                .tag("available", "true").counter().count()).isEqualTo(1.0);
    }

    @Test
    void recordsUnavailableCorrelationWithoutInventingAQueryId() throws Exception {
        var observability = observability();
        startServer(Map.of(), "{\"data\":[]}");

        client(observability).execute(query(), securityContext());

        verify(observability.span()).tag("trino_query_id.available", "false");
        verify(observability.span(), never()).tag(eq("trino_query_id"), anyString());
        assertThat(observability.registry().get("reporting_cube_query_correlation_total")
                .tag("available", "false").counter().count()).isEqualTo(1.0);
    }

    @Test
    void canonicalizesRawAndDailyAlertResultsToAlertCount() throws Exception {
        var observability = observability();
        startServer(Map.of(), """
                {"data":[
                  {"alert_summary.alert_type":"SPEEDING","alert_summary.alert_count":"5"},
                  {"alert_daily_summary.alert_count":"7"}
                ]}
                """);

        var result = client(observability).execute(
                new CubeQuery(
                        List.of("alert_summary.alert_count", "alert_daily_summary.alert_count"),
                        List.of("alert_summary.alert_type"),
                        List.of()),
                securityContext());

        assertThat(result.rows()).containsExactly(
                Map.of("alert.type", "SPEEDING", "alert.count", 5L),
                Map.of("alert.count", 7L));
    }

    private HttpCubeClient client(Observability observability) {
        return new HttpCubeClient("http://127.0.0.1:" + server.getAddress().getPort(), "test-secret",
                observability.tracer(), observability.registry());
    }

    private Observability observability() {
        var tracer = mock(Tracer.class);
        var span = mock(Span.class);
        when(tracer.currentSpan()).thenReturn(span);
        return new Observability(tracer, span, new SimpleMeterRegistry());
    }

    private void startServer(Map<String, String> headers, String body) throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/cubejs-api/v1/load", exchange -> {
            headers.forEach((name, value) -> exchange.getResponseHeaders().add(name, value));
            var response = body.getBytes();
            exchange.sendResponseHeaders(200, response.length);
            exchange.getResponseBody().write(response);
            exchange.close();
        });
        server.start();
    }

    private CubeQuery query() {
        return new CubeQuery(List.of("unit_daily_activity.total_distance"), List.of(), List.of());
    }

    private ReportingSecurityContext securityContext() {
        return new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());
    }

    private record Observability(Tracer tracer, Span span, SimpleMeterRegistry registry) {
    }
}
