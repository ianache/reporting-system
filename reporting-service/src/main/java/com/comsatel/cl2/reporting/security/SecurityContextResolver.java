package com.comsatel.cl2.reporting.security;

import org.springframework.security.oauth2.jwt.Jwt;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.Map;
import java.util.Set;

public final class SecurityContextResolver {
    private final String[] tenantClaims;
    private final String[] distributorIdsClaims;
    private final String[] customerIdsClaims;
    private final String[] unitIdsClaims;

    public SecurityContextResolver() {
        this(new String[]{"tenant_id", "tenantId", "detalle.tenant_id"},
                new String[]{"distributor_ids", "distributor_id"},
                new String[]{"customer_ids", "customer_id"},
                new String[]{"unit_ids", "unit_id"});
    }

    public SecurityContextResolver(String tenantClaim, String distributorIdsClaim,
                                   String customerIdsClaim, String unitIdsClaim) {
        this(new String[]{tenantClaim}, new String[]{distributorIdsClaim},
                new String[]{customerIdsClaim}, new String[]{unitIdsClaim});
    }

    private SecurityContextResolver(String[] tenantClaims, String[] distributorIdsClaims,
                                    String[] customerIdsClaims, String[] unitIdsClaims) {
        this.tenantClaims = requiredClaimNames(tenantClaims);
        this.distributorIdsClaims = requiredClaimNames(distributorIdsClaims);
        this.customerIdsClaims = requiredClaimNames(customerIdsClaims);
        this.unitIdsClaims = requiredClaimNames(unitIdsClaims);
    }

    public ReportingSecurityContext resolve(Jwt jwt) {
        if (jwt == null) {
            throw new IllegalArgumentException("A validated JWT is required");
        }
        var tenantId = firstString(jwt, tenantClaims);
        if (tenantId == null || tenantId.isBlank()) {
            throw new IllegalArgumentException("A tenant claim is required");
        }
        return new ReportingSecurityContext(tenantId, jwt.getSubject(), roles(jwt),
                ids(jwt, distributorIdsClaims), ids(jwt, customerIdsClaims), ids(jwt, unitIdsClaims));
    }

    private String[] requiredClaimNames(String[] names) {
        if (names == null || names.length == 0) throw new IllegalArgumentException("A claim name is required");
        for (var name : names) {
            if (name == null || name.isBlank()) throw new IllegalArgumentException("A claim name is required");
        }
        return names.clone();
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
        if (value == null) return Set.of();
        var result = String.valueOf(value);
        return result.isBlank() ? Set.of() : Set.of(result);
    }
}
