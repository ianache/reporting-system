package com.comsatel.cl2.reporting.security;

import java.util.LinkedHashMap;
import java.util.Map;

public final class CubeSecurityContextMapper {
    public Map<String, Object> toClaims(ReportingSecurityContext context) {
        if (context == null || context.tenantId() == null || context.tenantId().isBlank()) {
            throw new IllegalArgumentException("A trusted tenant is required");
        }
        var claims = new LinkedHashMap<String, Object>();
        claims.put("tenant_id", context.tenantId());
        claims.put("user_id", context.userId());
        claims.put("roles", context.roles());
        claims.put("distributor_ids", context.distributorIds());
        claims.put("customer_ids", context.customerIds());
        claims.put("unit_ids", context.unitIds());
        return Map.copyOf(claims);
    }
}
