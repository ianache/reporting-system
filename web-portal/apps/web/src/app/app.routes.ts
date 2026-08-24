import { Route } from '@angular/router';
import { Component } from '@angular/core';

@Component({ selector: 'web-placeholder', standalone: true, template: `<p>Pendiente</p>` })
class PlaceholderComponent {}

export const routes: Route[] = [
  {
    path: '',
    loadComponent: () => import('@web-portal/feature-catalog').then((m) => m.CatalogComponent),
    title: 'Catálogo · CL2 Reporting',
  },
  {
    path: 'designer',
    loadComponent: () => import('./designer-page-shell.component').then((m) => m.DesignerPageShellComponent),
    title: 'Designer · CL2 Reporting',
  },
  {
    path: 'admin',
    loadComponent: () => import('@web-portal/feature-admin').then((m) => m.AdminComponent),
    title: 'Modelo semántico · CL2 Reporting',
  },
  { path: 'evidence', component: PlaceholderComponent, title: 'Evidencia PoC · CL2 Reporting' },
];
