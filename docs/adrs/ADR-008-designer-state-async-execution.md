---
title: "ADR-008: Estado del Designer y ejecución asíncrona"
type: ADR
status: proposed
date: 2026-08-23
decision-makers:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
consulted:
  - "UX/Product"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - reporting
  - frontend
  - angular
  - designer
  - async-execution
---

# ADR-008: Estado del Designer y ejecución asíncrona

## Contexto

El mockup `design-system/project/Plataforma Reporting CL2.dc.html` define un
Report Designer donde el usuario elige dataset, dimensions, metrics y filtros,
ve la `CanonicalSemanticQuery` resultante como chips en vivo, y ejecuta la
consulta. La ejecución puede resolver en cinco estados mutuamente excluyentes:
sin ejecutar, en curso, completada, movida a segundo plano (consulta grande) o
en error tipado (timeout, proveedor no disponible, dataset prohibido).

`reporting-service` hoy solo expone ejecución síncrona
(`/api/v1/semantic/query`, `/query-with-hot`); no existe todavía un modelo de
Report Job ni una cola. ADR-005 ya asigna "Ejecución asíncrona" y "Report
Jobs" al ownership de CL2 (no de Cube Core), pero no fija dónde vive esa
orquestación. Este ADR decide únicamente el diseño del lado del frontend —
cómo se modela el estado del Designer y cómo espera observar el progreso de
un job — sin comprometer todavía qué servicio poseerá la cola de jobs.

## Decisión

### Máquina de estados explícita

El Designer modela la ejecución como un tipo discriminado con estados
mutuamente excluyentes — `idle | running | done | async | error` — en vez de
banderas booleanas independientes (`isLoading`, `hasError`, `isAsync`, ...).
Esto impide combinaciones inválidas (p. ej. `running` y `error` a la vez) que
sí serían representables con booleans sueltos. Con Angular 22 esto se
implementa con `signals`/`computed`; no se adopta NgRx u otra librería de
estado dedicada para este alcance — la máquina de estados vive en un único
servicio del feature Designer y no hay suficiente estado compartido
cross-feature todavía que justifique esa dependencia adicional.

### Un único modelo de query

Los chips de `CanonicalSemanticQuery` que se muestran en vivo se derivan del
mismo objeto tipado que se envía a `reporting-service` (a través del BFF,
ADR-007) — no existe una representación de UI paralela que pueda
desincronizarse del payload real enviado.

### Interacción para consultas movidas a segundo plano

Para el estado `async`, el Angular hace **polling con backoff corto** (p. ej.
1s → 2s → 4s, con techo) contra un endpoint de estado de job, en vez de
WebSocket/SSE. Se prefiere polling para la v1 porque:

- El umbral async del PRD aplica a consultas puntuales de tipo "large
  historical" (P3), no a un flujo de eventos en tiempo real.
- Es más simple de operar detrás de un BFF con sesión server-side (ADR-007)
  sin mantener conexiones persistentes por usuario.
- No exige infraestructura adicional (gateway de WebSocket, sticky sessions)
  antes de que exista evidencia de que el polling es insuficiente.

El frontend consume un contrato de estado de job (`queued | running | done |
failed`, con progreso opcional) sin asumir qué componente lo produce.

### Fuera de esta decisión

Dónde vive la cola de jobs (`reporting-service`, NestJS, u otro componente) y
cómo se persiste queda **abierto como trabajo futuro**; no existe hoy en el
backend. Este ADR solo fija el contrato de estado y el patrón de interacción
que el Designer debe soportar cuando esa pieza exista.

## Consecuencias

- El Designer puede desarrollarse y probarse (incluyendo sus estados `async`
  y `error`) contra un stub del contrato de job antes de que exista una cola
  real en el backend.
- Si en el futuro se decide usar WebSocket/SSE para progreso en tiempo real,
  es un cambio localizado al mecanismo de transporte del estado de job, no a
  la máquina de estados del Designer ni al modelo de query.
- Queda pendiente un ADR de seguimiento cuando se decida el ownership de la
  cola de jobs (ver ADR-007 y ADR-005), que deberá especificar semántica de
  reintentos, cancelación y expiración de resultados.

## Validación

- Reproducir en el Designer los cinco estados del mockup con datos simulados
  (`sin resultados`, `ejecutando`, `movida a segundo plano`, `error tipado`
  para timeout/proveedor no disponible/dataset prohibido, `completada` con
  vista tabla y gráfico).
- Confirmar que los chips de `CanonicalSemanticQuery` cambian exclusivamente
  como función del modelo de query, verificable con una prueba que mute el
  modelo y aserte el chip renderizado, sin pasar por el estado de UI.
