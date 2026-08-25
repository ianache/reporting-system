import {
  ChangeDetectionStrategy,
  Component,
  EventEmitter,
  Input,
  Output,
} from '@angular/core';

@Component({
  selector: 'web-chip',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <button
      type="button"
      class="chip"
      [class.active]="active"
      [class]="variant"
      (click)="activate.emit()"
    >
      {{ label }}
    </button>
  `,
  styles: [
    `
      .chip {
        font-family: var(--font-sans);
        font-size: 12.5px;
        padding: 7px 11px;
        cursor: pointer;
        border: 1px solid var(--color-border);
        background: var(--color-surface);
        color: var(--color-text-primary);
      }
      .chip.active {
        border-color: var(--color-accent);
        background: var(--color-accent);
        color: var(--color-surface);
      }
    `,
  ],
})
export class ChipComponent {
  @Input({ required: true }) label = '';
  @Input() active = false;
  @Input() variant: 'toggle' | 'dataset' | 'display' = 'toggle';
  @Output() activate = new EventEmitter<void>();
}
