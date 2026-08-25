import { ChangeDetectionStrategy, Component } from '@angular/core';
import { BadgeComponent } from '@web-portal/ui';
import {
  ADMIN_DIMENSION_FIXTURES,
  ADMIN_METRIC_FIXTURES,
} from '@web-portal/mock-data';

@Component({
  selector: 'web-admin',
  standalone: true,
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="admin">
      <p class="eyebrow">ADMINISTRACIÓN</p>
      <h1>Modelo semántico</h1>
      <div class="columns">
        <div class="card">
          <p class="card-title">DIMENSIONS · MAPEO FÍSICO</p>
          @for (dimension of dimensions; track dimension.name) {
            <div class="row" data-testid="admin-dimension-row">
              <span>{{ dimension.name }}</span>
              <span class="mono">{{ dimension.mapping }}</span>
              <web-badge
                [state]="dimension.state"
                [tone]="dimension.state === 'activo' ? 'positive' : 'warning'"
              />
            </div>
          }
        </div>
        <div class="card">
          <p class="card-title">METRICS · AGREGACIÓN</p>
          @for (metric of metrics; track metric.name) {
            <div class="row" data-testid="admin-metric-row">
              <span>{{ metric.name }}</span>
              <span class="mono">{{ metric.mapping }}</span>
              <web-badge
                [state]="metric.state"
                [tone]="metric.state === 'activo' ? 'positive' : 'warning'"
              />
            </div>
          }
        </div>
      </div>
    </main>
  `,
  styles: [
    `
      .admin {
        padding: 40px 48px 64px;
        max-width: 1400px;
        margin: 0 auto;
      }
      .eyebrow {
        font-family: var(--font-mono);
        font-size: 12px;
        letter-spacing: 0.14em;
        color: var(--color-accent);
      }
      .columns {
        display: grid;
        grid-template-columns: 1fr 1fr;
        gap: 28px;
        margin-top: 28px;
      }
      .card {
        background: var(--color-surface);
        border: 1px solid var(--color-border);
      }
      .card-title {
        font-family: var(--font-mono);
        font-size: 11px;
        letter-spacing: 0.12em;
        color: var(--color-text-secondary);
        margin: 0;
        padding: 14px 22px;
        border-bottom: 1px solid var(--color-border);
        background: var(--color-surface-muted);
      }
      .row {
        display: grid;
        grid-template-columns: 1.1fr 1.4fr 0.7fr;
        gap: 16px;
        padding: 14px 22px;
        border-bottom: 1px solid var(--color-border-muted);
        align-items: center;
      }
      .mono {
        font-family: var(--font-mono);
        font-size: 12px;
        color: var(--color-text-secondary);
      }
    `,
  ],
})
export class AdminComponent {
  readonly dimensions = ADMIN_DIMENSION_FIXTURES;
  readonly metrics = ADMIN_METRIC_FIXTURES;
}
