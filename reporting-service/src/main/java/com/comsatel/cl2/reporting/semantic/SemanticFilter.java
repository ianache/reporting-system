package com.comsatel.cl2.reporting.semantic;

import java.util.List;

public record SemanticFilter(String field, FilterOperator operator, List<String> values) {
    public SemanticFilter {
        values = List.copyOf(values);
    }
}
