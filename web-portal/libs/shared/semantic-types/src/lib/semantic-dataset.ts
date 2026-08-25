import { SemanticDimension, SemanticMetric } from './semantic-query';

export interface SemanticDataset {
  id: string;
  dimensions: SemanticDimension[];
  metrics: SemanticMetric[];
}
