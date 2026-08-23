package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.semantic.FilterOperator;
import com.comsatel.cl2.reporting.semantic.SemanticDimension;
import com.comsatel.cl2.reporting.semantic.SemanticFilter;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class CubeQueryMapperTest {
    @Test
    void mapsCanonicalMembersAndFiltersToCubeNames() {
        var query = new SemanticQuery(
                "vehicleActivity",
                List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")),
                List.of(new SemanticFilter("tenant.id", FilterOperator.EQUALS, List.of("TENANT-A"))),
                List.of()
        );

        var cubeQuery = new CubeQueryMapper().toCubeQuery(query);

        assertThat(cubeQuery.measures()).containsExactly("unit_daily_activity.total_distance");
        assertThat(cubeQuery.dimensions()).containsExactly("unit_daily_activity.unit_id");
        assertThat(cubeQuery.filters()).containsExactly(new CubeFilter(
                "unit_daily_activity.tenant_id", "equals", List.of("TENANT-A")));
    }

    @Test
    void mapsTripAndAlertMetricsForVehicleActivity() {
        var query = new SemanticQuery(
                "vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("trip.count"), new SemanticMetric("alert.count")),
                List.of(), List.of());

        var cubeQuery = new CubeQueryMapper().toCubeQuery(query);

        assertThat(cubeQuery.measures()).containsExactly(
                "trip_summary.trip_count", "alert_daily_summary.alert_count");
    }

    @Test
    void mapsAlertCountAtRawTypeGrainWhenAlertTypeIsSelected() {
        var query = new SemanticQuery(
                "vehicleActivity",
                List.of(new SemanticDimension("unit.id"), new SemanticDimension("alert.type")),
                List.of(new SemanticMetric("alert.count")), List.of(), List.of());

        var cubeQuery = new CubeQueryMapper().toCubeQuery(query);

        assertThat(cubeQuery.measures()).containsExactly("alert_summary.alert_count");
        assertThat(cubeQuery.dimensions()).containsExactly(
                "unit_daily_activity.unit_id", "alert_summary.alert_type");
    }

    @Test
    void mapsAlertCountAtRawTypeGrainWhenAlertTypeIsFiltered() {
        var query = new SemanticQuery(
                "vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("alert.count")),
                List.of(new SemanticFilter("alert.type", FilterOperator.EQUALS, List.of("SPEEDING"))), List.of());

        var cubeQuery = new CubeQueryMapper().toCubeQuery(query);

        assertThat(cubeQuery.measures()).containsExactly("alert_summary.alert_count");
        assertThat(cubeQuery.filters()).containsExactly(new CubeFilter(
                "alert_summary.alert_type", "equals", List.of("SPEEDING")));
    }
}
