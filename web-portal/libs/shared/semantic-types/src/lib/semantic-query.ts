export interface SemanticDimension {
  id: string;
}

export interface SemanticMetric {
  id: string;
}

export type FilterOperator =
  | 'EQUALS'
  | 'BETWEEN'
  | 'GREATER_THAN'
  | 'LESS_THAN';

export interface SemanticFilter {
  field: string;
  operator: FilterOperator;
  values: string[];
}

export type SortDirection = 'ASC' | 'DESC';

export interface SemanticSort {
  field: string;
  direction: SortDirection;
}

export interface SemanticQuery {
  dataset: string;
  dimensions: SemanticDimension[];
  metrics: SemanticMetric[];
  filters: SemanticFilter[];
  sorts: SemanticSort[];
}
