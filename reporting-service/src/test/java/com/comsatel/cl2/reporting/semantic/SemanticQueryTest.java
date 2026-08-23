package com.comsatel.cl2.reporting.semantic;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SemanticQueryTest {
    @Test
    void createsAnImmutableCanonicalQuery() {
        var query = new SemanticQuery(
                "vehicleActivity",
                List.of(new SemanticDimension("vehicle.unitId")),
                List.of(new SemanticMetric("distance.total")),
                List.of(new SemanticFilter("calendar.date", FilterOperator.BETWEEN, List.of("2026-08-01", "2026-08-31"))),
                List.of(new SemanticSort("distance.total", SortDirection.DESC))
        );

        assertThat(query.dataset()).isEqualTo("vehicleActivity");
        assertThat(query.dimensions()).containsExactly(new SemanticDimension("vehicle.unitId"));
        assertThat(query.filters().getFirst().operator()).isEqualTo(FilterOperator.BETWEEN);
        assertThat(query.sorts().getFirst().direction()).isEqualTo(SortDirection.DESC);

        assertThatThrownBy(() -> query.dimensions().add(new SemanticDimension("calendar.day")))
                .isInstanceOf(UnsupportedOperationException.class);
    }
}
