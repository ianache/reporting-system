import { ChangeDetectionStrategy, Component } from '@angular/core';
import { BadgeComponent } from '@web-portal/ui';
import { HYPOTHESIS_FIXTURES, SCENARIO_FIXTURES } from '@web-portal/mock-data';

@Component({
  selector: 'web-evidence',
  standalone: true,
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="evidence">
      <p class="eyebrow">EVIDENCIA DE LA POC</p>
      <h1>Scorecard</h1>
      <div class="columns">
        <div class="card">
          <p class="card-title">HIPÓTESIS</p>
          @for (hypothesis of hypotheses; track hypothesis.id) {
            <div class="row" data-testid="hypothesis-row">
              <span class="mono">{{ hypothesis.id }}</span>
              <span>{{ hypothesis.label }}</span>
              <web-badge
                [state]="hypothesis.state"
                [tone]="toneFor(hypothesis.state)"
              />
            </div>
          }
        </div>
        <div class="card">
          <p class="card-title">LATENCIA POR ESCENARIO · COLD / WARM</p>
          @for (scenario of scenarios; track scenario.id) {
            <div class="scenario-row" data-testid="scenario-row">
              <span class="mono">{{ scenario.id }}</span>
              <span class="mono"
                >cold {{ scenario.coldSeconds.toFixed(1) }} s · warm
                {{ scenario.warmSeconds.toFixed(1) }} s</span
              >
            </div>
          }
        </div>
      </div>
    </main>
  `,
  styles: [
    `
      .evidence {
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
        grid-template-columns: 1.3fr 1fr;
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
        grid-template-columns: 50px 1fr 110px;
        gap: 16px;
        padding: 14px 22px;
        border-bottom: 1px solid var(--color-border-muted);
        align-items: center;
      }
      .scenario-row {
        display: flex;
        justify-content: space-between;
        padding: 14px 22px;
        border-bottom: 1px solid var(--color-border-muted);
      }
      .mono {
        font-family: var(--font-mono);
        font-size: 12px;
      }
    `,
  ],
})
export class EvidenceComponent {
  readonly hypotheses = HYPOTHESIS_FIXTURES;
  readonly scenarios = SCENARIO_FIXTURES;

  toneFor(state: string): 'positive' | 'warning' | 'negative' {
    if (state === 'PASS') return 'positive';
    if (state === 'EN CURSO' || state === 'PARCIAL') return 'warning';
    return 'negative';
  }
}
