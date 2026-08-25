import { Type } from '@angular/core';

export function loadHarnessPanel(): Promise<Type<unknown> | null> {
  return import('@web-portal/dev-harness').then((m) => m.HarnessPanelComponent);
}
