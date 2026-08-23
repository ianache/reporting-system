---
title: "ADR-004: Seguridad semántica multitenant"
type: ADR
status: proposed
date: 2026-08-22
decision-makers:
  - "Arquitectura CL2"
  - "Seguridad"
consulted:
  - "Equipo de Desarrollo CL2"
  - "QA"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - security
  - multitenancy
  - keycloak
  - cube-core
---

# ADR-004: Seguridad semántica multitenant

## Contexto

CL2 es multitenant. Los reportes no pueden depender de filtros voluntarios enviados por el cliente para aplicar aislamiento.

El alcance puede incluir tenant, distribuidor, cliente, flota/unidad y permisos sobre datasets o métricas.

## Decisión

Keycloak/CL2 seguirá siendo la autoridad de identidad y autorización. Cube Core recibirá únicamente un `SecurityContext` derivado de identidad validada.

```text
Keycloak JWT
     ↓
CL2 Reporting API
     ↓
Validated SecurityContext
     ↓
Cube Access Policies
     ↓
Semantic Query
     ↓
Trino
```

## SecurityContext canónico

```json
{
  "tenantId": "TENANT-A",
  "userId": "USER-123",
  "roles": ["REPORT_VIEWER"],
  "distributorIds": ["DIST-01"],
  "customerIds": ["CUSTOMER-A1"],
  "unitIds": []
}
```

## Reglas

- `tenantId` efectivo no será aceptado como decisión de seguridad desde el Report Designer.
- El backend deriva el contexto desde JWT/autorización.
- Los filtros funcionales del usuario se combinan con restricciones obligatorias de seguridad.
- Las restricciones semánticas deben cubrir filas y miembros/campos cuando aplique.
- Las decisiones deben quedar auditables.

## Pruebas negativas obligatorias

- Tenant A → datos B: DENY.
- Customer A1 → unidad A21 fuera de alcance: DENY.
- Tenant A → unidad de Tenant B: DENY.
- Dataset prohibido: DENY.
- Métrica prohibida: DENY.
- Request manipulado: DENY.
- SecurityContext ausente/inválido: DENY.

## Criterio de rechazo

Una fuga de datos cross-tenant es un blocker arquitectónico y causa de rechazo de la solución probada.
