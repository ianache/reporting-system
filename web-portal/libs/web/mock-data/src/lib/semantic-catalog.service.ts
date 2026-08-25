import { Injectable } from '@angular/core';
import { CatalogDataset, DATASET_FIXTURES } from './fixtures';

@Injectable({ providedIn: 'root' })
export class SemanticCatalogService {
  listDatasets(): Promise<CatalogDataset[]> {
    return Promise.resolve(DATASET_FIXTURES);
  }
}
