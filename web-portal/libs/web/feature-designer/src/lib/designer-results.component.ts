import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { ColumnValuePipe } from '@web-portal/ui';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-results',
  standalone: true,
  imports: [ColumnValuePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @switch (state.run().status) {
      @case ('idle') {
        <div class="panel idle">
          <p class="hint">SIN RESULTADOS</p>
          <p>
            Elige un dataset, al menos una dimensión y una métrica, y ejecuta la
            consulta.
          </p>
        </div>
      }
      @case ('running') {
        <div class="panel running">
          <p>Ejecutando consulta</p>
        </div>
      }
      @case ('async') {
        <div class="panel async">
          <p class="hint">EJECUCIÓN ASÍNCRONA</p>
          <h2>
            La consulta excede el umbral interactivo y se ha movido a segundo
            plano
          </h2>
          <p>{{ asyncEstimate() }}</p>
        </div>
      }
      @case ('error') {
        <div class="panel error">
          <span class="code">{{ errorInfo()?.code }}</span>
          <span class="http">HTTP {{ errorInfo()?.httpStatus }}</span>
          <h2>{{ errorInfo()?.title }}</h2>
          <p>{{ errorInfo()?.body }}</p>
          <pre>{{ errorInfo()?.trace }}</pre>
          <button type="button" (click)="state.reset()">
            Volver a la consulta
          </button>
        </div>
      }
      @case ('done') {
        <div class="panel done">
          <div class="view-tabs">
            <button
              type="button"
              [class.active]="state.view() === 'table'"
              (click)="state.setView('table')"
            >
              Tabla
            </button>
            <button
              type="button"
              [class.active]="state.view() === 'chart'"
              (click)="state.setView('chart')"
            >
              Gráfico
            </button>
          </div>
          @if (state.view() === 'table') {
            <div class="table">
              <div class="header-row">
                @for (column of doneResult()?.columns; track column) {
                  <span>{{ column }}</span>
                }
              </div>
              @for (row of doneResult()?.rows; track $index) {
                <div class="row" data-testid="result-row">
                  @for (column of doneResult()?.columns; track column) {
                    <span>{{ row[column] | columnValue: column }}</span>
                  }
                </div>
              }
            </div>
          } @else {
            <div class="chart">
              @for (row of doneResult()?.rows; track $index) {
                <div class="bar-row" data-testid="result-bar">
                  <span>{{
                    row[doneResult()?.columns?.[0] ?? '']
                      | columnValue: doneResult()?.columns?.[0] ?? ''
                  }}</span>
                  <span>{{
                    row[doneResult()?.columns?.[1] ?? '']
                      | columnValue: doneResult()?.columns?.[1] ?? ''
                  }}</span>
                </div>
              }
            </div>
          }
        </div>
      }
    }
  `,
  styles: [
    `
      .panel {
        border: 1px solid var(--color-border);
        background: var(--color-surface);
        padding: 32px;
        min-height: 360px;
      }
      .hint {
        font-family: var(--font-mono);
        font-size: 13px;
        letter-spacing: 0.1em;
        color: var(--color-text-muted);
      }
      .panel.error {
        border-color: var(--color-accent);
      }
      .panel.error .code {
        font-family: var(--font-mono);
        font-size: 11px;
        background: var(--color-accent);
        color: var(--color-surface);
        padding: 5px 9px;
        margin-right: 8px;
      }
      pre {
        font-family: var(--font-mono);
        font-size: 12px;
        background: var(--color-surface-muted);
        border: 1px solid var(--color-border-muted);
        padding: 16px;
      }
      .view-tabs {
        display: flex;
        gap: 2px;
        margin-bottom: 16px;
      }
      .view-tabs button {
        font-family: var(--font-sans);
        font-size: 13px;
        padding: 9px 18px;
        border: 1px solid var(--color-border);
        background: var(--color-surface);
        cursor: pointer;
      }
      .view-tabs button.active {
        background: var(--color-dark-surface);
        color: var(--color-surface);
        border-color: var(--color-dark-surface);
      }
      .header-row,
      .row {
        display: grid;
        grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
        gap: 20px;
        padding: 12px 0;
        border-bottom: 1px solid var(--color-border-muted);
      }
      .bar-row {
        display: flex;
        justify-content: space-between;
        padding: 8px 0;
        border-bottom: 1px solid var(--color-border-muted);
      }
    `,
  ],
})
export class DesignerResultsComponent {
  readonly state = inject(DesignerStateService);

  asyncEstimate() {
    const run = this.state.run();
    return run.status === 'async' ? run.estimateLabel : '';
  }

  errorInfo() {
    const run = this.state.run();
    return run.status === 'error' ? run.error : undefined;
  }

  doneResult() {
    const run = this.state.run();
    return run.status === 'done' ? run.result : undefined;
  }
}
