package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.semantic.SemanticResult;

import java.util.List;
import java.util.Map;

public record CombinedSemanticResult(SemanticResult historical, List<Map<String, Object>> hot) {
    public CombinedSemanticResult {
        hot = hot.stream().map(Map::copyOf).toList();
    }
}
