package com.comsatel.cl2.reporting;

import com.comsatel.cl2.reporting.security.SecurityContextResolver;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.Jwt;

import java.time.Instant;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
class ApplicationContextTest {
    @Autowired
    private SecurityContextResolver resolver;

    @Test
    void contextLoads() {
    }

    @Test
    void defaultResolverBeanPreservesLegacyClaimAliases() {
        var context = resolver.resolve(new Jwt("token", Instant.now(), Instant.now().plusSeconds(300),
                Map.of("alg", "RS256"), Map.of(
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
}
