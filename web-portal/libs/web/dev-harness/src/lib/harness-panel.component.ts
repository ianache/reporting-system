import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { DesignerStateService } from '@web-portal/feature-designer';

@Component({
  selector: 'web-harness-panel',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="harness">
      <p class="label">POC HARNESS</p>
      <button type="button" (click)="state.execute(true)">warm cache</button>
      <button type="button" (click)="state.execute(false)">cold cache</button>
      <button
        type="button"
        data-testid="sim-async"
        (click)="state.simulateAsync()"
      >
        large historical → async
      </button>
      <button
        type="button"
        data-testid="sim-timeout"
        (click)="state.simulateError('timeout')"
      >
        query timeout
      </button>
      <button
        type="button"
        (click)="state.simulateError('provider-unavailable')"
      >
        cube unavailable
      </button>
      <button type="button" (click)="state.simulateError('forbidden')">
        dataset prohibido
      </button>
    </div>
  `,
  styles: [
    `
      /* The harness is the mockup's always-visible "POC HARNESS" footer bar. The
       page it sits under fills the viewport, so it is pinned to the bottom of
       the viewport instead of living below the fold. Sticky (not fixed) keeps
       it in flow, so it never overlaps the end of the page content. */
      :host {
        display: block;
        position: sticky;
        bottom: 0;
        z-index: 20;
      }
      .harness {
        display: flex;
        align-items: center;
        gap: 12px;
        padding: 12px 28px;
        background: var(--color-dark-surface);
        flex-wrap: wrap;
      }
      .label {
        font-family: var(--font-mono);
        font-size: 11px;
        letter-spacing: 0.14em;
        color: var(--color-dark-text-accent);
      }
      button {
        font-family: var(--font-mono);
        font-size: 11px;
        background: transparent;
        border: 1px solid var(--color-dark-border);
        color: var(--color-dark-text-muted);
        padding: 6px 11px;
        cursor: pointer;
      }
    `,
  ],
})
export class HarnessPanelComponent {
  readonly state = inject(DesignerStateService);
}
