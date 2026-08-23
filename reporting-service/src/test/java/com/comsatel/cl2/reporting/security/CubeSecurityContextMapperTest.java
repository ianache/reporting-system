package com.comsatel.cl2.reporting.security;

import org.junit.jupiter.api.Test;

import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;

class CubeSecurityContextMapperTest {
    @Test
    void mapsTrustedScopeWithoutAllowingCallerPayload() {
        var context = new ReportingSecurityContext("TENANT-A", "user-7",
                Set.of("report.viewer"), Set.of("DIST-A"), Set.of("CUSTOMER-A1"), Set.of("A11"));

        var mapped = new CubeSecurityContextMapper().toClaims(context);

        assertThat(mapped).containsEntry("tenant_id", "TENANT-A")
                .containsEntry("customer_ids", Set.of("CUSTOMER-A1"))
                .containsEntry("unit_ids", Set.of("A11"))
                .doesNotContainKey("tenantId");
    }
}
