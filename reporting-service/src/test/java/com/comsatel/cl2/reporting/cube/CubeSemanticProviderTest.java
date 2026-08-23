package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.comsatel.cl2.reporting.semantic.SemanticDimension;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import com.comsatel.cl2.reporting.semantic.SemanticResult;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CubeSemanticProviderTest {
    @Test
    void exposesTypedQueryEngineFailure() {
        CubeClient client = (query, ignored) -> {
            throw new QueryEngineUnavailableException("Cube unavailable", new java.io.IOException("refused"));
        };
        var provider = new CubeSemanticProvider(client, new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")), List.of(), List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());

        assertThatThrownBy(() -> provider.execute(query, context))
                .isInstanceOf(QueryEngineUnavailableException.class)
                .hasMessage("Cube unavailable");
    }

    @Test
    void injectsTrustedTenantScopeBeforeCallingCube() {
        CubeQuery[] captured = new CubeQuery[1];
        CubeClient client = (query, ignored) -> {
            captured[0] = query;
            return new SemanticResult(List.of("unit.id", "distance.total"),
                    List.of(Map.of("unit.id", "A11", "distance.total", 10.0)));
        };
        var provider = new CubeSemanticProvider(client, new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")), List.of(), List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of(), Set.of());

        var result = provider.execute(query, context);

        assertThat(captured[0].filters()).contains(new CubeFilter(
                "unit_daily_activity.tenant_id", "equals", List.of("TENANT-A")));
        assertThat(result.rows()).containsExactly(Map.of("unit.id", "A11", "distance.total", 10.0));
    }

    @Test
    void injectsTrustedCustomerScopeAlongsideTenantEvenWhenQueryRequestsAnotherTenant() {
        CubeQuery[] captured = new CubeQuery[1];
        CubeClient client = (query, ignored) -> {
            captured[0] = query;
            return new SemanticResult(List.of(), List.of());
        };
        var provider = new CubeSemanticProvider(client, new CubeQueryMapper());
        var query = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")),
                List.of(new com.comsatel.cl2.reporting.semantic.SemanticFilter(
                        "tenant.id", com.comsatel.cl2.reporting.semantic.FilterOperator.EQUALS, List.of("TENANT-B"))),
                List.of());
        var context = new ReportingSecurityContext("TENANT-A", "USER-1", Set.of(), Set.of(), Set.of("CUSTOMER-A1"), Set.of());

        provider.execute(query, context);

        assertThat(captured[0].filters()).contains(
                new CubeFilter("unit_daily_activity.tenant_id", "equals", List.of("TENANT-A")),
                new CubeFilter("unit_daily_activity.customer_id", "equals", List.of("CUSTOMER-A1")));
    }
}
