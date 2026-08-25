import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { ChipComponent } from '@web-portal/ui';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-picker',
  standalone: true,
  imports: [ChipComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <aside class="picker">
      <p class="section-label">1 · DATASET</p>
      <div class="dataset-list">
        @for (dataset of state.datasets(); track dataset.id) {
          <button
            type="button"
            data-testid="dataset-option"
            class="dataset-option"
            [class.active]="dataset.id === state.query().dataset"
            (click)="state.setDataset(dataset.id)"
          >
            {{ dataset.label }}
          </button>
        }
      </div>

      <p class="section-label">2 · DIMENSIONS</p>
      <div class="chip-row">
        @for (
          dimension of state.currentDataset()?.dimensions ?? [];
          track dimension.id
        ) {
          <span data-testid="dimension-chip">
            <web-chip
              [label]="dimension.label"
              [active]="isDimensionSelected(dimension.id)"
              (activate)="state.toggleDimension(dimension.id)"
            />
          </span>
        }
      </div>

      <p class="section-label">3 · METRICS</p>
      <div class="chip-row">
        @for (
          metric of state.currentDataset()?.metrics ?? [];
          track metric.id
        ) {
          <span data-testid="metric-chip">
            <web-chip
              [label]="metric.label"
              [active]="isMetricSelected(metric.id)"
              (activate)="state.toggleMetric(metric.id)"
            />
          </span>
        }
      </div>

      <p class="section-label">CANONICAL SEMANTIC QUERY</p>
      <div class="chip-row query-chips">
        <span class="query-chip dataset"
          >dataset: {{ state.query().dataset }}</span
        >
        @for (dimension of state.query().dimensions; track dimension.id) {
          <span class="query-chip dimension">{{ dimension.id }}</span>
        }
        @for (metric of state.query().metrics; track metric.id) {
          <span class="query-chip metric">{{ metric.id }}</span>
        }
      </div>
    </aside>
  `,
  styles: [
    `
      .picker {
        padding: 24px 22px;
        background: var(--color-surface);
        border-right: 1px solid var(--color-border);
      }
      .section-label {
        font-family: var(--font-mono);
        font-size: 11px;
        letter-spacing: 0.14em;
        color: var(--color-accent);
        margin: 18px 0 10px;
      }
      .dataset-list {
        display: flex;
        flex-direction: column;
        gap: 6px;
      }
      .dataset-option {
        text-align: left;
        cursor: pointer;
        padding: 11px 13px;
        background: var(--color-surface);
        border: 1px solid var(--color-border);
      }
      .dataset-option.active {
        border-color: var(--color-accent);
      }
      .chip-row {
        display: flex;
        flex-wrap: wrap;
        gap: 6px;
      }
      .query-chip {
        font-family: var(--font-mono);
        font-size: 11.5px;
        padding: 5px 9px;
      }
      .query-chip.dataset {
        background: var(--color-dark-surface);
        color: var(--color-surface);
      }
      .query-chip.dimension {
        border: 1px solid var(--color-input-border);
        color: var(--color-text-primary);
      }
      .query-chip.metric {
        border: 1px solid var(--color-accent);
        color: var(--color-accent);
      }
    `,
  ],
})
export class DesignerPickerComponent {
  readonly state = inject(DesignerStateService);

  isDimensionSelected(id: string): boolean {
    return this.state.query().dimensions.some((d) => d.id === id);
  }

  isMetricSelected(id: string): boolean {
    return this.state.query().metrics.some((m) => m.id === id);
  }
}
