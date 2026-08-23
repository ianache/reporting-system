---
title: "ADR-007: Frontend stack e integración con SecurityContext"
type: ADR
status: proposed
date: 2026-08-23
decision-makers:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
consulted:
  - "Seguridad"
  - "UX/Product"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - reporting
  - frontend
  - angular
  - nestjs
  - bff
  - security-context
---

# ADR-007: Frontend stack e integración con SecurityContext

## Contexto

CL2 Reporting necesita una plataforma productiva (Report Designer, Report
Viewer, Catálogo, Administración del modelo semántico) más allá del PoC de
`reporting-service`. El estándar organizacional ya establecido para este tipo
de producto es **Angular** en el frontend y **NestJS** en servicios Node. El
mockup `design-system/project/Plataforma Reporting CL2.dc.html` valida la
superficie funcional esperada (Catálogo, Designer, Administración, Evidencia
PoC, vista móvil) sobre el mismo `ReportDefinition`/`SecurityContext` que ya
expone `reporting-service`.

`reporting-service` (Spring Boot) ya expone `/api/v1/semantic/query` y
`/query-with-hot`, protegidos por JWT de Keycloak, y ya resuelve el
`SecurityContext` (tenant, distribuidor, cliente, unidad) vía
`SecurityContextResolver` (ADR-004). Cualquier capa nueva entre el navegador y
`reporting-service` debe evitar duplicar esa lógica de seguridad o crear una
segunda fuente de verdad para el `SecurityContext`.

## Decisión

Adoptar **Angular 22** como SPA y **NestJS** como Backend-for-Frontend (BFF)
entre Angular y `reporting-service`:

```text
Angular 22 (SPA)
      ↓  cookie httpOnly; Secure; SameSite=Strict
NestJS (BFF)
      ↓  Authorization: Bearer <JWT relay>
reporting-service (Spring Boot)
      ↓
SecurityContextResolver → SemanticProvider → Cube Core
```

### Sesión y token

- NestJS ejecuta el flujo OIDC Authorization Code + PKCE contra el mismo
  Keycloak (`issuer-uri`/`jwks-uri`) ya configurado en
  `reporting-service/src/main/resources/application.yml`. El JWT se guarda en
  sesión server-side; el navegador solo recibe una cookie de sesión
  `httpOnly`, `Secure`, `SameSite=Strict`.
- Angular nunca decodifica ni almacena el JWT. Un endpoint `/me` de NestJS
  expone al frontend únicamente los campos necesarios para la UI (tenant,
  cliente, roles) leídos del token ya validado.
- En cada llamada hacia `reporting-service`, NestJS reenvía el JWT real
  (**token relay**), sin re-derivar ni re-mapear claims. `SecurityContextResolver`
  sigue siendo la única fuente de verdad para tenant/distribuidor/cliente/unidad;
  NestJS no implementa una segunda interpretación del `SecurityContext`.

### Contrato canónico, no un DSL nuevo

- NestJS consume el mismo contrato JSON (`SemanticQuery`/`SemanticResult`) que
  `reporting-service` ya expone. Puede adaptar/agregar respuestas para
  conveniencia de UI (p. ej. combinar metadata de catálogo con resultados de
  una consulta), pero no introduce su propio lenguaje de consulta ni persiste
  Cube Query JSON — extiende el límite de anti-corrupción de ADR-002 a esta
  capa en vez de crearle una ruta paralela.
- `ReportDefinition`, catálogo, versionado y demás capacidades de
  "ownership de CL2" listadas en ADR-005 se implementan en NestJS/Angular, no
  en `reporting-service` ni en Cube Core.

## Alternativas consideradas

- **SPA con OIDC directo (Angular sostiene el token)**: Angular ejecuta PKCE
  contra Keycloak y envía el Bearer token directamente a NestJS y a
  `reporting-service`. Se descarta como decisión por defecto porque expone el
  JWT (con claims de tenant/cliente) a código ejecutándose en el navegador,
  ampliando la superficie de robo de token vía XSS frente al patrón BFF con
  cookie httpOnly.

## Consecuencias

- El navegador nunca posee un JWT válido para `reporting-service`; un XSS en
  Angular no puede exfiltrar un token reutilizable contra la API.
- NestJS pasa a ser un componente con estado (sesión), lo que exige una
  estrategia de almacenamiento de sesión (p. ej. Redis, ya contemplado como
  componente condicional en el PRD) y su propia disponibilidad/escalado
  horizontal con sesión compartida.
- Cualquier cambio en los claims que expone Keycloak sigue resolviéndose en un
  único lugar (`SecurityContextResolver`), no en dos.
- Se añade un salto de red (Angular → NestJS → reporting-service) frente a
  llamar `reporting-service` directamente; debe medirse su impacto en latencia
  interactiva (targets P50/P95 de la PRD) durante la implementación.

## Validación

- Confirmar que un JWT nunca es observable desde el navegador (DevTools,
  `document.cookie`, `localStorage`, `sessionStorage`) en ningún flujo.
- Repetir las pruebas de aislamiento multitenant de ADR-004 (Tenant A → datos
  B: DENY, etc.) atravesando NestJS, no solo contra `reporting-service`
  directamente.
- Verificar que un cambio en el modelo semántico (`SemanticModelRegistry`) o
  en el contrato de `reporting-service` no requiere cambios en la lógica de
  seguridad de NestJS, solo en el mapeo de presentación.
