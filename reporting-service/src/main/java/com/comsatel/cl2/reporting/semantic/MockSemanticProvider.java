package com.comsatel.cl2.reporting.semantic;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;

import java.util.List;
import java.util.Map;
import java.util.Optional;

public final class MockSemanticProvider implements SemanticProvider {
    private static final SemanticDataset VEHICLE_ACTIVITY = new SemanticDataset(
            "vehicleActivity",
            List.of(new SemanticDimension("unit.id")),
            List.of(new SemanticMetric("distance.total"))
    );

    @Override
    public List<SemanticDataset> getDatasets() {
        return List.of(VEHICLE_ACTIVITY);
    }

    @Override
    public Optional<SemanticDataset> getDataset(String id) {
        return getDatasets().stream().filter(dataset -> dataset.id().equals(id)).findFirst();
    }

    @Override
    public void validate(SemanticQuery query, ReportingSecurityContext securityContext) {
        if (securityContext == null || securityContext.tenantId() == null || securityContext.tenantId().isBlank()) {
            throw new IllegalArgumentException("A tenant is required");
        }
        if (getDataset(query.dataset()).isEmpty()) {
            throw new IllegalArgumentException("Unknown semantic dataset: " + query.dataset());
        }
    }

    @Override
    public SemanticResult execute(SemanticQuery query, ReportingSecurityContext securityContext) {
        validate(query, securityContext);
        return new SemanticResult(
                List.of("unit.id", "distance.total"),
                List.of(
                        Map.of("unit.id", "A11", "distance.total", 10.0),
                        Map.of("unit.id", "A12", "distance.total", 20.0)
                )
        );
    }

    @Override
    public String explain(SemanticQuery query, ReportingSecurityContext securityContext) {
        validate(query, securityContext);
        return "Mock semantic execution for dataset " + query.dataset();
    }
}
