import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';

@Component({
  selector: 'web-root',
  standalone: true,
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="shell">
      <header class="topbar">
        <div class="brand">
          <p class="wordmark">CL2 REPORTING</p>
          <nav class="tabs">
            <a
              routerLink="/"
              routerLinkActive="active"
              [routerLinkActiveOptions]="{ exact: true }"
              >Reportes</a
            >
            <a routerLink="/designer" routerLinkActive="active">Designer</a>
            <a routerLink="/admin" routerLinkActive="active"
              >Modelo semántico</a
            >
            <a routerLink="/evidence" routerLinkActive="active"
              >Evidencia PoC</a
            >
          </nav>
        </div>
        <div class="security-context">
          <span class="tenant">TENANT-A</span>
          <span class="claim">CUSTOMER-A1</span>
          <span class="claim">REPORT_VIEWER</span>
        </div>
      </header>
      <main>
        <router-outlet />
      </main>
    </div>
  `,
  styles: [
    `
      .shell {
        min-height: 100vh;
        display: flex;
        flex-direction: column;
      }
      .topbar {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 32px;
        padding: 0 28px;
        height: 60px;
        background: var(--color-dark-surface);
        color: var(--color-surface);
      }
      .brand {
        display: flex;
        align-items: center;
        gap: 28px;
      }
      .wordmark {
        font-family: var(--font-mono);
        font-size: 13px;
        letter-spacing: 0.16em;
        margin: 0;
      }
      .tabs {
        display: flex;
        gap: 4px;
      }
      .tabs a {
        font-family: var(--font-sans);
        font-size: 14px;
        font-weight: 500;
        padding: 8px 14px;
        color: var(--color-dark-text-muted);
        text-decoration: none;
        cursor: pointer;
      }
      .tabs a.active {
        background: var(--color-surface);
        color: var(--color-text-primary);
      }
      .security-context {
        display: flex;
        gap: 6px;
        align-items: center;
      }
      .security-context .tenant {
        font-family: var(--font-mono);
        font-size: 12px;
        background: var(--color-accent);
        color: var(--color-surface);
        padding: 5px 9px;
      }
      .security-context .claim {
        font-family: var(--font-mono);
        font-size: 12px;
        border: 1px solid var(--color-dark-border);
        color: var(--color-dark-text-accent);
        padding: 4px 9px;
      }
      main {
        flex: 1;
      }
    `,
  ],
})
export class AppComponent {}
