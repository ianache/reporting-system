package com.comsatel.cl2.reporting.security;

import com.comsatel.cl2.reporting.cube.CubeClient;
import com.comsatel.cl2.reporting.cube.CubeFilter;
import com.comsatel.cl2.reporting.cube.CubeQuery;
import com.comsatel.cl2.reporting.cube.CubeQueryMapper;
import com.comsatel.cl2.reporting.cube.CubeSemanticProvider;
import com.comsatel.cl2.reporting.semantic.FilterOperator;
import com.comsatel.cl2.reporting.semantic.SemanticDimension;
import com.comsatel.cl2.reporting.semantic.SemanticFilter;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import com.comsatel.cl2.reporting.semantic.SemanticResult;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.Jwt;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.assertThatIllegalArgumentException;

@SpringBootTest(properties = {
        "app.security.claims.tenant-id=cl2_tenant",
        "app.security.claims.distributor-ids=cl2_distributors",
        "app.security.claims.customer-ids=cl2_customers",
        "app.security.claims.unit-ids=cl2_units"
})
class ProductionClaimsMappingTest {
    @Autowired
    private SecurityContextResolver resolver;

    @Test
    void mapsConfiguredScalarAndArrayClaimsIntoTrustedImmutableScopes() {
        var context = resolver.resolve(jwt(Map.of(
                "sub", "user-7",
                "cl2_tenant", "TENANT-A",
                "cl2_distributors", "DIST-A",
                "cl2_customers", List.of("CUSTOMER-A1", "CUSTOMER-A2"),
                "cl2_units", List.of("A11", "A12"))));

        assertThat(context.tenantId()).isEqualTo("TENANT-A");
        assertThat(context.distributorIds()).containsExactly("DIST-A");
        assertThat(context.customerIds()).containsExactlyInAnyOrder("CUSTOMER-A1", "CUSTOMER-A2");
        assertThat(context.unitIds()).containsExactlyInAnyOrder("A11", "A12");
        assertThatThrownBy(() -> context.unitIds().add("B11"))
                .isInstanceOf(UnsupportedOperationException.class);
    }

    @Test
    void deniesLegacyTenantWhenConfiguredTenantClaimIsMissing() {
        assertThatIllegalArgumentException().isThrownBy(() -> resolver.resolve(jwt(Map.of(
                        "sub", "user-7",
                        "tenant_id", "TENANT-A"))))
                .withMessageContaining("tenant");
    }

    @Test
    void conflictingPayloadIdsCannotWidenConfiguredClaimScopes() {
        var context = resolver.resolve(jwt(Map.of(
                "sub", "user-7",
                "cl2_tenant", "TENANT-A",
                "cl2_distributors", "DIST-A",
                "cl2_customers", "CUSTOMER-A1",
                "cl2_units", "A11")));
        CubeQuery[] captured = new CubeQuery[1];
        CubeClient client = (query, ignored) -> {
            captured[0] = query;
            return new SemanticResult(List.of(), List.of());
        };
        var provider = new CubeSemanticProvider(client, new CubeQueryMapper());
        var payload = new SemanticQuery("vehicleActivity", List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")), List.of(
                new SemanticFilter("tenant.id", FilterOperator.EQUALS, List.of("TENANT-B")),
                new SemanticFilter("customer.id", FilterOperator.EQUALS, List.of("CUSTOMER-B1")),
                new SemanticFilter("unit.id", FilterOperator.EQUALS, List.of("B11"))), List.of());

        provider.execute(payload, context);

        assertThat(captured[0].filters()).contains(
                new CubeFilter("unit_daily_activity.tenant_id", "equals", List.of("TENANT-A")),
                new CubeFilter("unit_daily_activity.distributor_id", "equals", List.of("DIST-A")),
                new CubeFilter("unit_daily_activity.customer_id", "equals", List.of("CUSTOMER-A1")),
                new CubeFilter("unit_daily_activity.unit_id", "equals", List.of("A11")));
    }

    private Jwt jwt(Map<String, Object> claims) {
        return new Jwt("token", Instant.now(), Instant.now().plusSeconds(300),
                Map.of("alg", "RS256"), claims);
    }
}
