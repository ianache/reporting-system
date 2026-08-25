import {
  ChangeDetectionStrategy,
  Component,
  inject,
  signal,
} from '@angular/core';
import { Router } from '@angular/router';
import { ReportsService, ReportSummary } from '@web-portal/mock-data';

@Component({
  selector: 'web-catalog',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="catalog">
      <div class="head">
        <div>
          <p class="eyebrow">CATÁLOGO</p>
          <h1>Reportes</h1>
        </div>
        <button type="button" class="primary" (click)="goToDesigner()">
          Nuevo reporte
        </button>
      </div>
      <div class="tabs">
        <button
          type="button"
          data-testid="tab-mine"
          [class.active]="scope() === 'mine'"
          (click)="setScope('mine')"
        >
          Mis reportes
        </button>
        <button
          type="button"
          data-testid="tab-shared"
          [class.active]="scope() === 'shared'"
          (click)="setScope('shared')"
        >
          Compartidos conmigo
        </button>
      </div>
      <div class="table">
        <div class="header-row">
          <span>NOMBRE</span><span>DATASET</span><span>ACTUALIZADO</span
          ><span>AUTOR</span><span>VERSIÓN</span>
        </div>
        @for (report of reports(); track report.id) {
          <div
            class="row"
            data-testid="report-row"
            role="button"
            tabindex="0"
            (click)="goToDesigner()"
            (keydown.enter)="goToDesigner()"
            (keydown.space)="goToDesigner()"
          >
            <span>{{ report.name }}</span>
            <span>{{ report.dataset }}</span>
            <span>{{ report.updatedLabel }}</span>
            <span>{{ report.author }}</span>
            <span>{{ report.version }}</span>
          </div>
        }
      </div>
    </main>
  `,
  styles: [
    `
      .catalog {
        padding: 40px 48px 64px;
        max-width: 1400px;
        margin: 0 auto;
      }
      .head {
        display: flex;
        align-items: flex-end;
        justify-content: space-between;
        margin-bottom: 32px;
      }
      .eyebrow {
        font-family: var(--font-mono);
        font-size: 12px;
        letter-spacing: 0.14em;
        color: var(--color-accent);
      }
      h1 {
        font-size: 34px;
        font-weight: 600;
        margin: 0;
      }
      .primary {
        font-family: var(--font-sans);
        font-size: 14px;
        font-weight: 500;
        background: var(--color-accent);
        color: var(--color-surface);
        border: none;
        padding: 12px 20px;
        cursor: pointer;
      }
      .tabs button {
        font-family: var(--font-sans);
        font-size: 13px;
        font-weight: 500;
        padding: 11px 18px;
        cursor: pointer;
        background: var(--color-border-muted);
        color: var(--color-text-secondary);
        border: 1px solid var(--color-border);
      }
      .tabs button.active {
        background: var(--color-surface);
        color: var(--color-text-primary);
      }
      .table {
        background: var(--color-surface);
        border: 1px solid var(--color-border);
      }
      .header-row,
      .row {
        display: grid;
        grid-template-columns: 2.2fr 1.3fr 1fr 0.9fr 0.7fr;
        gap: 24px;
        padding: 14px 24px;
        border-bottom: 1px solid var(--color-border-muted);
      }
      .header-row {
        font-family: var(--font-mono);
        font-size: 11px;
        letter-spacing: 0.12em;
        color: var(--color-text-secondary);
        background: var(--color-surface-muted);
      }
      .row {
        cursor: pointer;
      }
    `,
  ],
})
export class CatalogComponent {
  private readonly reportsService = inject(ReportsService);
  private readonly router = inject(Router);

  readonly scope = signal<'mine' | 'shared'>('mine');
  readonly reports = signal<ReportSummary[]>([]);

  constructor() {
    this.load();
  }

  setScope(scope: 'mine' | 'shared'): void {
    this.scope.set(scope);
    this.load();
  }

  goToDesigner(): void {
    this.router.navigateByUrl('/designer');
  }

  private load(): void {
    this.reportsService
      .list(this.scope())
      .then((reports) => this.reports.set(reports));
  }
}
