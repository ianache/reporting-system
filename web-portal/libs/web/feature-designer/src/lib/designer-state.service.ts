import { Injectable, computed, inject, signal } from '@angular/core';
import {
  SemanticQuery,
  SemanticResult,
} from '@web-portal/shared/semantic-types';
import {
  CatalogDataset,
  ERROR_FIXTURES,
  SemanticCatalogService,
  SemanticQueryService,
  TypedError,
} from '@web-portal/mock-data';

export type DesignerRunState =
  | { status: 'idle' }
  | { status: 'running'; cache: 'hit' | 'miss' }
  | { status: 'async'; estimateLabel: string }
  | { status: 'error'; error: TypedError }
  | {
      status: 'done';
      result: SemanticResult;
      cache: 'hit' | 'miss';
      latencyLabel: string;
    };

const INITIAL_QUERY: SemanticQuery = {
  dataset: 'vehicleActivity',
  dimensions: [],
  metrics: [],
  filters: [],
  sorts: [],
};

@Injectable({ providedIn: 'root' })
export class DesignerStateService {
  private readonly catalog = inject(SemanticCatalogService);
  private readonly queryService = inject(SemanticQueryService);

  private readonly _query = signal<SemanticQuery>(INITIAL_QUERY);
  private readonly _run = signal<DesignerRunState>({ status: 'idle' });
  private readonly _view = signal<'table' | 'chart'>('table');
  private readonly _datasets = signal<CatalogDataset[]>([]);

  readonly query = this._query.asReadonly();
  readonly run = this._run.asReadonly();
  readonly view = this._view.asReadonly();
  readonly datasets = this._datasets.asReadonly();

  readonly currentDataset = computed(() =>
    this._datasets().find((d) => d.id === this._query().dataset),
  );

  constructor() {
    this.catalog
      .listDatasets()
      .then((datasets) => this._datasets.set(datasets));
  }

  setDataset(id: string): void {
    this._query.update((q) => ({
      ...q,
      dataset: id,
      dimensions: [],
      metrics: [],
    }));
    this._run.set({ status: 'idle' });
  }

  toggleDimension(id: string): void {
    this._query.update((q) => ({
      ...q,
      dimensions: q.dimensions.some((d) => d.id === id)
        ? q.dimensions.filter((d) => d.id !== id)
        : [...q.dimensions, { id }],
    }));
    this._run.set({ status: 'idle' });
  }

  toggleMetric(id: string): void {
    this._query.update((q) => ({
      ...q,
      metrics: q.metrics.some((m) => m.id === id)
        ? q.metrics.filter((m) => m.id !== id)
        : [...q.metrics, { id }],
    }));
    this._run.set({ status: 'idle' });
  }

  setView(view: 'table' | 'chart'): void {
    this._view.set(view);
  }

  execute(cacheHit = false): void {
    this._run.set({ status: 'running', cache: cacheHit ? 'hit' : 'miss' });
    this.queryService
      .execute(this._query(), { cacheHit })
      .then(({ result, cache, latencyLabel }) => {
        this._run.set({ status: 'done', result, cache, latencyLabel });
      });
  }

  reset(): void {
    this._run.set({ status: 'idle' });
  }

  simulateAsync(): void {
    this._run.set({
      status: 'async',
      estimateLabel: 'Estimado 38 s para 500 unidades sobre 12 meses.',
    });
  }

  simulateError(kind: 'timeout' | 'provider-unavailable' | 'forbidden'): void {
    this._run.set({ status: 'error', error: ERROR_FIXTURES[kind] });
  }
}
