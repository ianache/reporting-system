import { ChangeDetectionStrategy, Component, signal, Type } from '@angular/core';
import { NgComponentOutlet } from '@angular/common';
import { DesignerPageComponent } from '@web-portal/feature-designer';
import { loadHarnessPanel } from './harness-loader';

@Component({
  selector: 'web-designer-page-shell',
  standalone: true,
  imports: [DesignerPageComponent, NgComponentOutlet],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <web-designer-page />
    @if (harnessComponent(); as harness) {
      <ng-container *ngComponentOutlet="harness" />
    }
  `,
})
export class DesignerPageShellComponent {
  readonly harnessComponent = signal<Type<unknown> | null>(null);

  constructor() {
    loadHarnessPanel().then((component) => this.harnessComponent.set(component));
  }
}
