package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.comsatel.cl2.reporting.semantic.SemanticDimension;
import com.comsatel.cl2.reporting.semantic.FilterOperator;
import com.comsatel.cl2.reporting.semantic.SemanticFilter;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import com.comsatel.cl2.reporting.semantic.SemanticResult;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;

@Tag("integration")
class CubeSemanticProviderIT {
    @Test
    void executesCanonicalQueryAgainstRunningCube() {
        var provider = new CubeSemanticProvider(
                new HttpCubeClient("http://localhost:4000", "phase0-secret"),
                new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")), List.of(), List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());

        var result = provider.execute(query, context);

        assertThat(result.rows()).hasSize(3);
        assertThat(result.rows()).extracting(row -> row.get("unit.id")).containsExactlyInAnyOrder("A11", "A12", "A21");
    }

    @Test
    void returnsDistanceTripsAndAlertsWithoutFanoutDuplication() {
        var provider = new CubeSemanticProvider(
                new HttpCubeClient("http://localhost:4000", "phase0-secret"),
                new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total"), new SemanticMetric("trip.count"),
                        new SemanticMetric("alert.count")), List.of(), List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());

        var result = provider.execute(query, context);

        assertThat(result.rows()).hasSize(3);
        var a11 = result.rows().stream().filter(row -> row.get("unit.id").equals("A11")).findFirst().orElseThrow();
        assertThat(a11).containsEntry("distance.total", 10.0)
                .containsEntry("trip.count", 3L)
                .containsEntry("alert.count", 7L);
    }

    @Test
    void returnsCustomerReportWithAggregates() {
        var result = execute(List.of(new SemanticDimension("customer.id")),
                List.of(new SemanticMetric("distance.total"), new SemanticMetric("trip.count"),
                        new SemanticMetric("alert.count")), List.of());

        assertThat(result.rows()).hasSize(2);
        var customerA1 = result.rows().stream().filter(row -> row.get("customer.id").equals("CUSTOMER-A1")).findFirst().orElseThrow();
        assertThat(customerA1).containsEntry("customer.id", "CUSTOMER-A1")
                .containsEntry("distance.total", 30.0).containsEntry("trip.count", 5L)
                .containsEntry("alert.count", 8L);
    }

    @Test
    void returnsAlertTypeBreakdown() {
        var result = execute(List.of(new SemanticDimension("unit.id"), new SemanticDimension("alert.type")),
                List.of(new SemanticMetric("alert.count")), List.of());

        assertThat(result.rows()).hasSize(4);
        assertThat(result.rows()).extracting(row -> row.get("alert.type"))
                .contains("SPEEDING", "IDLE");
        var speeding = result.rows().stream().filter(row -> row.get("unit.id").equals("A11")
                && row.get("alert.type").equals("SPEEDING")).findFirst().orElseThrow();
        var harshBraking = result.rows().stream().filter(row -> row.get("unit.id").equals("A11")
                && row.get("alert.type").equals("HARSH_BRAKING")).findFirst().orElseThrow();
        assertThat(speeding).containsEntry("alert.count", 5L);
        assertThat(harshBraking).containsEntry("alert.count", 2L);
    }

    @Test
    void returnsDrivingIndicatorsTogether() {
        var result = execute(List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total"), new SemanticMetric("speed.maximum"),
                        new SemanticMetric("speed.average"), new SemanticMetric("idle.total"),
                        new SemanticMetric("alert.count")), List.of());

        var a11 = result.rows().stream().filter(row -> row.get("unit.id").equals("A11")).findFirst().orElseThrow();
        assertThat(a11).containsEntry("speed.maximum", 80.0).containsEntry("speed.average", 45.0)
                .containsEntry("idle.total", 120L).containsEntry("alert.count", 7L);
    }

    @Test
    void returnsTimeSeriesByDay() {
        var result = execute(List.of(new SemanticDimension("unit.id"), new SemanticDimension("calendar.day")),
                List.of(new SemanticMetric("distance.total")), List.of());

        assertThat(result.rows()).hasSize(3);
        assertThat(result.rows()).allMatch(row -> row.containsKey("calendar.day")
                || row.containsKey("calendar.date"));
    }

    @Test
    void appliesCombinedCustomerDateAndSpeedFilters() {
        var filters = List.of(
                new SemanticFilter("customer.id", FilterOperator.EQUALS, List.of("CUSTOMER-A1")),
                new SemanticFilter("calendar.date", FilterOperator.BETWEEN, List.of("2026-08-01", "2026-08-31")),
                new SemanticFilter("speed.maximum", FilterOperator.GREATER_THAN, List.of("85")));
        var result = execute(List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")), filters);

        var row = result.rows().getFirst();
        assertThat(row).containsEntry("unit.id", "A12").containsEntry("distance.total", 20.0);
    }

    private SemanticResult execute(List<SemanticDimension> dimensions, List<SemanticMetric> metrics,
                                   List<SemanticFilter> filters) {
        var provider = new CubeSemanticProvider(new HttpCubeClient("http://localhost:4000", "phase0-secret"),
                new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", dimensions, metrics, filters, List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());
        return provider.execute(query, context);
    }
}
