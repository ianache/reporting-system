package com.comsatel.cl2.reporting.security;

import org.springframework.security.oauth2.jwt.Jwt;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.Map;
import java.util.Set;

public final class SecurityContextResolver {
    public ReportingSecurityContext resolve(Jwt jwt) {
        if (jwt == null) {
            throw new IllegalArgumentException("A validated JWT is required");
        }
        var tenantId = firstString(jwt, "tenant_id", "tenantId", "detalle.tenant_id");
        if (tenantId == null || tenantId.isBlank()) {
            throw new IllegalArgumentException("A tenant claim is required");
        }
        return new ReportingSecurityContext(tenantId, jwt.getSubject(), roles(jwt),
                ids(jwt, "distributor_ids", "distributor_id"),
                ids(jwt, "customer_ids", "customer_id"), ids(jwt, "unit_ids", "unit_id"));
    }

    private String firstString(Jwt jwt, String... names) {
        for (var name : names) {
            var value = jwt.getClaimAsString(name);
            if (value != null && !value.isBlank()) return value;
        }
        return null;
    }

    private Set<String> roles(Jwt jwt) {
        var result = new LinkedHashSet<String>(ids(jwt, "roles"));
        var realmAccess = jwt.getClaim("realm_access");
        if (realmAccess instanceof Map<?, ?> access) result.addAll(strings(access.get("roles")));
        return Set.copyOf(result);
    }

    private Set<String> ids(Jwt jwt, String... names) {
        var result = new LinkedHashSet<String>();
        for (var name : names) result.addAll(strings(jwt.getClaim(name)));
        return Set.copyOf(result);
    }

    private Set<String> strings(Object value) {
        if (value instanceof Collection<?> values) {
            var result = new LinkedHashSet<String>();
            values.stream().map(String::valueOf).filter(s -> !s.isBlank()).forEach(result::add);
            return result;
        }
        return value == null ? Set.of() : Set.of(String.valueOf(value));
    }
}
