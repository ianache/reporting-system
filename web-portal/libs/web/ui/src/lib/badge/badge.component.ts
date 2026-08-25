import { ChangeDetectionStrategy, Component, Input } from '@angular/core';

@Component({
  selector: 'web-badge',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<span class="badge" [class]="tone">{{ state }}</span>`,
  styles: [
    `
      .badge {
        font-family: var(--font-mono);
        font-size: 11px;
        letter-spacing: 0.06em;
        border: 1px solid currentColor;
        padding: 4px 8px;
        text-align: center;
        display: inline-block;
      }
      .badge.positive {
        color: var(--color-success);
      }
      .badge.warning {
        color: var(--color-warning);
      }
      .badge.negative {
        color: var(--color-accent);
      }
    `,
  ],
})
export class BadgeComponent {
  @Input({ required: true }) state = '';
  @Input() tone: 'positive' | 'warning' | 'negative' = 'positive';
}
