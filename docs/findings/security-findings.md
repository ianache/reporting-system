---
title: "Security findings"
date: 2026-08-22
status: pass
---

# Security findings

## Keycloak QA

- Realm: `microservicios`.
- Issuer: `https://oauth2.qa.comsatel.com.pe/realms/microservicios`.
- Client configured: `tenants-reporting-service`.
- Existing client scope reused: `personalizado`.
- Added protocol mapper: user attribute `tenant_id` → access-token claim `tenant_id`.
- The real token check returned the expected issuer, client `tenants-reporting-service` and a populated `tenant_id` claim.
- No client secret or administrator credential is stored in the repository.

## Backend enforcement

- Spring Security is configured as an OAuth2 resource server with issuer validation and JWKS signature validation.
- `SecurityContextResolver` derives the tenant and scope only from the validated `Jwt`.
- The report payload cannot replace the effective tenant because the provider appends trusted tenant/customer/unit filters.
- Missing tenant claim is denied.

## Cube enforcement

- `cube/cube.js` maps the trusted `tenant_id` into the Cube application context.
- `queryRewrite` always appends the tenant filter and rejects requests without a tenant context.
- A direct Cube request carrying a Tenant-A JWT and a conflicting Tenant-B filter returned zero rows for the conflict.

## Evidence

- Unit tests: 10 passing.
- Integration tests: 7 passing through Cube/Trino.
- Foundation Trino verification: PASS with four seeded rows across Tenant A (A11, A12, A21) and Tenant B (B11).
- Foundation Cube verification: PASS.
- Keycloak token verification: PASS.
- Spring resource-server verification: unauthenticated request 401; Keycloak-authenticated request reached routing (404 on the intentionally missing endpoint), proving JWT validation.

## Gate 3 status

**PASS for the current PoC slice.** No cross-tenant rows were observed through the backend or direct Cube query-rewrite test. Full production authorization still requires mapping the real distributor/customer/unit claims used by each CL2 user profile.
