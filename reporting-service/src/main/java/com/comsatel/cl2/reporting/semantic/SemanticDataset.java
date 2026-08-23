package com.comsatel.cl2.reporting.semantic;

import java.util.List;

public record SemanticDataset(String id, List<SemanticDimension> dimensions, List<SemanticMetric> metrics) {
    public SemanticDataset {
        dimensions = List.copyOf(dimensions);
        metrics = List.copyOf(metrics);
    }
}
