package com.comsatel.cl2.reporting.operations;

import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.Set;

public final class ConfiguredTenantRegistry implements TenantRegistry {
    private final Set<String> tenantIds;

    public ConfiguredTenantRegistry(String csv) {
        if (csv == null || csv.isBlank()) {
            throw new IllegalArgumentException("tenant configuration must not be blank");
        }

        var configuredIds = new LinkedHashSet<String>();
        for (var tenantId : Arrays.stream(csv.split(",", -1)).map(String::trim).toList()) {
            if (tenantId.isEmpty()) {
                throw new IllegalArgumentException("tenant IDs must not be blank");
            }
            if (!configuredIds.add(tenantId)) {
                throw new IllegalArgumentException("duplicate tenant ID: " + tenantId);
            }
        }
        tenantIds = Set.copyOf(configuredIds);
    }

    @Override
    public Set<String> tenantIds() {
        return tenantIds;
    }
}
