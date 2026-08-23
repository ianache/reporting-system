package com.comsatel.cl2.reporting.semantic;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class SemanticModelRegistryTest {
    private final SemanticModelRegistry registry = new SemanticModelRegistry();

    @Test
    void preservesV1ReportDefinitionAcrossV2AndV3() {
        var v1 = new ReportDefinition("fleet-distance", 1, "vehicleActivity",
                List.of(new SemanticMetric("distance.total")));
        registry.validate(v1);
        assertThat(registry.metrics(2).stream().map(SemanticMetric::id))
                .containsExactly("distance.total", "distance.averageDaily");
        registry.validate(new ReportDefinition(v1.id(), 3, v1.dataset(), v1.metrics()));
        assertThat(registry.isDeprecated(3, "distance.total")).isTrue();
    }
}
