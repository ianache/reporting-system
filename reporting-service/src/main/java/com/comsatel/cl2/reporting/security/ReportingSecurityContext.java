package com.comsatel.cl2.reporting.security;

import java.util.Set;

public record ReportingSecurityContext(
        String tenantId,
        String userId,
        Set<String> roles,
        Set<String> distributorIds,
        Set<String> customerIds,
        Set<String> unitIds
) {
    public ReportingSecurityContext {
        roles = Set.copyOf(roles);
        distributorIds = Set.copyOf(distributorIds);
        customerIds = Set.copyOf(customerIds);
        unitIds = Set.copyOf(unitIds);
    }
}
