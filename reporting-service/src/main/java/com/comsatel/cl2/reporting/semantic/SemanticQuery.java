package com.comsatel.cl2.reporting.semantic;

import java.util.List;

public record SemanticQuery(
        String dataset,
        List<SemanticDimension> dimensions,
        List<SemanticMetric> metrics,
        List<SemanticFilter> filters,
        List<SemanticSort> sorts
) {
    public SemanticQuery {
        dimensions = List.copyOf(dimensions);
        metrics = List.copyOf(metrics);
        filters = List.copyOf(filters);
        sorts = List.copyOf(sorts);
    }
}
