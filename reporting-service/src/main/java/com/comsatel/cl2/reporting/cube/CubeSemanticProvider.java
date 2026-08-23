package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.comsatel.cl2.reporting.semantic.SemanticDataset;
import com.comsatel.cl2.reporting.semantic.SemanticDimension;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticProvider;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import com.comsatel.cl2.reporting.semantic.SemanticResult;

import java.util.List;
import java.util.Optional;

public final class CubeSemanticProvider implements SemanticProvider {
    private static final SemanticDataset VEHICLE_ACTIVITY = new SemanticDataset(
            "vehicleActivity",
            List.of(new SemanticDimension("unit.id")),
            List.of(new SemanticMetric("distance.total"))
    );

    private final CubeClient client;
    private final CubeQueryMapper mapper;

    public CubeSemanticProvider(CubeClient client, CubeQueryMapper mapper) {
        this.client = client;
        this.mapper = mapper;
    }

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
        var cubeQuery = mapper.toCubeQuery(query);
        var securedFilters = new java.util.ArrayList<>(cubeQuery.filters());
        securedFilters.add(new CubeFilter("unit_daily_activity.tenant_id", "equals", List.of(securityContext.tenantId())));
        if (!securityContext.distributorIds().isEmpty()) {
            securedFilters.add(new CubeFilter("unit_daily_activity.distributor_id", "equals", securityContext.distributorIds().stream().toList()));
        }
        if (!securityContext.customerIds().isEmpty()) {
            securedFilters.add(new CubeFilter("unit_daily_activity.customer_id", "equals", securityContext.customerIds().stream().toList()));
        }
        if (!securityContext.unitIds().isEmpty()) {
            securedFilters.add(new CubeFilter("unit_daily_activity.unit_id", "equals", securityContext.unitIds().stream().toList()));
        }
        var securedQuery = new CubeQuery(cubeQuery.measures(), cubeQuery.dimensions(), List.copyOf(securedFilters));
        return client.execute(securedQuery, securityContext);
    }

    @Override
    public String explain(SemanticQuery query, ReportingSecurityContext securityContext) {
        validate(query, securityContext);
        return "Cube semantic provider for dataset " + query.dataset();
    }

}
