---
title: "ADR-009: Estrategia móvil diferida"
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
  - mobile
  - scope
---

# ADR-009: Estrategia móvil diferida

## Contexto

El mockup `design-system/project/Plataforma Reporting CL2.dc.html` incluye una
vista "Móvil" de solo lectura: abre reportes ya guardados y muestra sus
resultados sobre la misma `ReportDefinition`/`SecurityContext` que la vista de
escritorio, sin exponer el Designer ("el móvil lee, no construye"). Esa
vista ya está diseñada, pero no implica que deba construirse en la primera
iteración de la plataforma productiva.

Se evaluaron tres direcciones:

1. **Responsive único con modo lectura restringido en móvil** — una sola SPA
   Angular (ADR-007) con rutas lazy-loaded; en viewport móvil se oculta
   Designer/Administración y solo se listan/visualizan reportes guardados. Un
   solo codebase y un solo deploy comparten todo el API layer; el bundle del
   Designer no se descarga en móvil gracias al lazy loading.
2. **PWA instalable separada** — shell Angular propio y liviano, mismo BFF,
   con potencial de notificaciones push cuando termina un job asíncrono
   (ADR-008). Introduce un segundo frontend a mantener y duplica parte del
   cableado de sesión/autenticación.
3. **Diferir** — no construir ninguna experiencia móvil dedicada todavía;
   solo responsive web genérico (sin distinguir un modo lectura), y revisar
   móvil (responsive restringido o PWA) cuando exista evidencia real de uso
   desde dispositivos móviles.

## Decisión

**Diferir.** La primera iteración de la plataforma productiva no incluye una
experiencia móvil dedicada. Se entrega únicamente la SPA Angular de escritorio
(ADR-007/ADR-008) con comportamiento responsive genérico (sin layout, sin
funcionalidad, ni modo lectura restringido pensados específicamente para
móvil).

## Razones

- El PRD de este PoC excluye explícitamente "Report Designer productivo" y
  "Dashboards productivos" del alcance actual; construir además una
  experiencia móvil dedicada antes de validar el Designer de escritorio
  adelanta trabajo sobre una superficie que aún puede cambiar.
- No existe todavía evidencia de demanda de uso móvil por parte de los
  usuarios de CL2 Reporting que priorice esta inversión frente a otras
  capacidades de ADR-005 (Report Jobs, exportación, scheduling).
- El mockup deja registrado el diseño de la vista lectora, por lo que
  retomarlo no parte de cero cuando se decida.

## Condiciones para revisitar

Reabrir esta decisión cuando ocurra alguna de:

- El Report Designer y Report Viewer de escritorio están en producción y
  existe telemetría de acceso desde dispositivos móviles.
- Un stakeholder de negocio prioriza explícitamente consulta móvil de
  reportes (p. ej. supervisores en campo) sobre otro ítem del backlog de
  ADR-005.
- Se decide construir notificaciones (alertas de job asíncrono completado,
  ADR-008) que naturalmente requieran una app instalable.

Al revisitar, evaluar primero la opción 1 (responsive con modo lectura
restringido) por menor costo de mantenimiento frente a la opción 2 (PWA
separada), salvo que el caso de uso exija capacidades nativas (push,
instalación) que la opción 1 no pueda cubrir.

## Consecuencias

- Ningún trabajo de este ADR bloquea ADR-007/ADR-008; la SPA de escritorio se
  construye sin restricciones de diseño impuestas por un caso móvil.
- Si se ignora esta decisión y se construye código específico de móvil de
  forma incremental sin pasar por este ADR, se corre el riesgo de una
  experiencia móvil parcial y no gobernada; cualquier trabajo móvil debe
  reabrir este documento primero.
