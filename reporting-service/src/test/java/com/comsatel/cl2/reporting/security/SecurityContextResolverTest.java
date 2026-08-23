package com.comsatel.cl2.reporting.security;

import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatIllegalArgumentException;

class SecurityContextResolverTest {
    private final SecurityContextResolver resolver = new SecurityContextResolver();

    @Test
    void derivesContextOnlyFromValidatedJwtClaims() {
        var jwt = jwt(Map.of(
                "sub", "user-7",
                "tenant_id", "TENANT-A",
                "realm_access", Map.of("roles", List.of("report.viewer")),
                "customer_ids", List.of("CUSTOMER-A1"),
                "unit_ids", List.of("A11", "A12")));

        var context = resolver.resolve(jwt);

        assertThat(context.tenantId()).isEqualTo("TENANT-A");
        assertThat(context.userId()).isEqualTo("user-7");
        assertThat(context.roles()).contains("report.viewer");
        assertThat(context.customerIds()).containsExactly("CUSTOMER-A1");
        assertThat(context.unitIds()).containsExactlyInAnyOrder("A11", "A12");
    }

    @Test
    void deniesTokenWithoutTenant() {
        var jwt = jwt(Map.of("sub", "user-7"));

        assertThatIllegalArgumentException().isThrownBy(() -> resolver.resolve(jwt))
                .withMessageContaining("tenant");
    }

    @Test
    void preservesLegacyClaimAliasesForTheDefaultResolver() {
        var context = resolver.resolve(jwt(Map.of(
                "sub", "user-7",
                "tenantId", "TENANT-A",
                "distributor_id", "DIST-A",
                "customer_id", "CUSTOMER-A1",
                "unit_id", "A11")));

        assertThat(context.tenantId()).isEqualTo("TENANT-A");
        assertThat(context.distributorIds()).containsExactly("DIST-A");
        assertThat(context.customerIds()).containsExactly("CUSTOMER-A1");
        assertThat(context.unitIds()).containsExactly("A11");
    }

    private Jwt jwt(Map<String, Object> claims) {
        return new Jwt("token", Instant.now(), Instant.now().plusSeconds(300),
                Map.of("alg", "RS256"), claims);
    }
}
