package com.comsatel.cl2.reporting.semantic;

import java.util.List;
import java.util.Map;

public record SemanticResult(List<String> columns, List<Map<String, Object>> rows) {
    public SemanticResult {
        columns = List.copyOf(columns);
        rows = rows.stream().map(Map::copyOf).toList();
    }
}
