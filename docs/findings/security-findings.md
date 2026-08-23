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
- Production claim names are configurable through `REPORTING_TENANT_CLAIM`,
  `REPORTING_DISTRIBUTOR_IDS_CLAIM`, `REPORTING_CUSTOMER_IDS_CLAIM`, and
  `REPORTING_UNIT_IDS_CLAIM`; scalar and array claim values are normalized to
  immutable scope sets.
- The report payload cannot replace the effective tenant because the provider appends trusted tenant/distributor/customer/unit filters.
- Missing tenant claim is denied.

## Cube enforcement

- `cube/cube.js` maps the trusted `tenant_id` into the Cube application context.
- `queryRewrite` always appends the tenant filter and rejects requests without a tenant context.
- A direct Cube request carrying a Tenant-A JWT and a conflicting Tenant-B filter returned zero rows for the conflict.
- `vehicle_activity_view` adds a native Cube row policy based on
  `securityContext.tenant_id` and uses an alert-type-safe daily aggregate;
  the application rewrite remains the required defense in depth.

## Evidence

- Focused authorization, bean-path, and mapping tests: 11 passing
  (`ApplicationContextTest`, `ProductionClaimsMappingTest`,
  `SecurityContextResolverTest`, `CubeSecurityContextMapperTest`, and
  `CubeQueryMapperTest`).
- Full Maven unit suite: 30 passing.
- Cube/Trino integration: historical seven-test foundation result; the
  multi-alert-type fixture has not been rerun against the currently reachable
  Cube deployment because it does not expose `vehicle_activity_view`.
- Foundation Trino verification: PASS with four seeded rows across Tenant A (A11, A12, A21) and Tenant B (B11).
- Foundation Cube verification: PASS.
- Keycloak token verification: historical foundation PASS; this task did not
  rerun it because live credentials/infrastructure were not supplied. The
  verification script now reads the configured tenant-claim name.
- Spring resource-server verification: unauthenticated request 401; Keycloak-authenticated request reached routing (404 on the intentionally missing endpoint), proving JWT validation.

## Gate 3 status

**PARTIAL for production authorization evidence.** No cross-tenant rows were
observed in the existing backend and direct Cube query-rewrite evidence, and
the configurable production-claim mapping is unit tested. The new native Cube
policy and joined-view query are covered by
`tests/foundation/verify-vehicle-activity-view.ps1`, but still require a live
Compose/Trino execution before they can be marked PASS.
