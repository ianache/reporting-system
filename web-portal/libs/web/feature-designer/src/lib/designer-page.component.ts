import {
  ChangeDetectionStrategy,
  Component,
  inject,
  signal,
} from '@angular/core';
import { DesignerPickerComponent } from './designer-picker.component';
import { DesignerResultsComponent } from './designer-results.component';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-page',
  standalone: true,
  imports: [DesignerPickerComponent, DesignerResultsComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="designer">
      <web-designer-picker />
      <section class="workspace">
        <div class="toolbar">
          <button type="button" (click)="saveOpen.set(true)">Guardar</button>
          <button type="button" class="primary" (click)="state.execute()">
            Ejecutar
          </button>
        </div>
        <div class="results">
          <web-designer-results />
        </div>
      </section>
    </div>

    @if (saveOpen()) {
      <div
        class="modal-backdrop"
        tabindex="-1"
        (click)="onBackdropClick($event)"
        (keydown.escape)="saveOpen.set(false)"
      >
        <div
          class="modal"
          role="dialog"
          aria-modal="true"
          aria-labelledby="save-report-title"
        >
          <h2 id="save-report-title">Guardar reporte</h2>
          <label>
            Nombre
            <input
              type="text"
              [value]="saveName()"
              (input)="onNameInput($event)"
            />
          </label>
          <label class="share">
            <input
              type="checkbox"
              [checked]="shareOn()"
              (change)="shareOn.set(!shareOn())"
            />
            Compartir con mi equipo. Cada usuario verá solo los datos que su
            SecurityContext permite.
          </label>
          <div class="actions">
            <button type="button" (click)="saveOpen.set(false)">
              Cancelar
            </button>
            <button type="button" class="primary" (click)="confirmSave()">
              Guardar
            </button>
          </div>
        </div>
      </div>
    }

    @if (toast(); as message) {
      <div class="toast">{{ message }}</div>
    }
  `,
  styles: [
    `
      .designer {
        display: flex;
        min-height: calc(100vh - 60px);
      }
      .workspace {
        flex: 1;
        display: flex;
        flex-direction: column;
      }
      .toolbar {
        display: flex;
        justify-content: flex-end;
        gap: 8px;
        padding: 18px 28px;
        background: var(--color-surface-muted);
        border-bottom: 1px solid var(--color-border);
      }
      .toolbar .primary {
        background: var(--color-accent);
        color: var(--color-surface);
        border: none;
        padding: 11px 20px;
        cursor: pointer;
      }
      .toolbar button:not(.primary) {
        background: transparent;
        border: 1px solid var(--color-input-border);
        padding: 10px 16px;
        cursor: pointer;
      }
      .results {
        flex: 1;
        padding: 28px;
      }
      .modal-backdrop {
        position: fixed;
        inset: 0;
        background: rgba(23, 20, 15, 0.45);
        display: flex;
        align-items: center;
        justify-content: center;
      }
      .modal {
        background: var(--color-surface);
        border: 1px solid var(--color-border);
        width: 480px;
        padding: 24px;
      }
      .modal label {
        display: block;
        margin: 16px 0;
      }
      .modal input[type='text'] {
        width: 100%;
        box-sizing: border-box;
        padding: 10px;
        border: 1px solid var(--color-input-border);
      }
      .actions {
        display: flex;
        justify-content: flex-end;
        gap: 10px;
      }
      .actions .primary {
        background: var(--color-accent);
        color: var(--color-surface);
        border: none;
        padding: 11px 20px;
        cursor: pointer;
      }
      .toast {
        position: fixed;
        bottom: 28px;
        left: 50%;
        transform: translateX(-50%);
        background: var(--color-dark-surface);
        color: var(--color-surface);
        padding: 14px 22px;
      }
    `,
  ],
})
export class DesignerPageComponent {
  readonly state = inject(DesignerStateService);

  readonly saveOpen = signal(false);
  readonly saveName = signal('Actividad diaria por vehículo');
  readonly shareOn = signal(true);
  readonly toast = signal<string | null>(null);

  /**
   * Dismisses only on a click on the backdrop itself — a click that bubbled up
   * from inside the dialog leaves it open (replaces a `stopPropagation()`
   * handler on the dialog, which made the dialog itself look interactive).
   */
  onBackdropClick(event: MouseEvent): void {
    if (event.target === event.currentTarget) {
      this.saveOpen.set(false);
    }
  }

  onNameInput(event: Event): void {
    this.saveName.set((event.target as HTMLInputElement).value);
  }

  confirmSave(): void {
    this.saveOpen.set(false);
    this.toast.set(`${this.saveName()} · guardado`);
    setTimeout(() => this.toast.set(null), 2600);
  }
}
