package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.semantic.SemanticResult;

import java.util.List;
import java.util.Map;
import java.time.Instant;

public record CombinedSemanticResult(
        SemanticResult historical,
        List<Map<String, Object>> hot,
        Instant hotObservedAt,
        Instant hotLatestEventAt,
        HotQueryResult.Consistency consistency
) {
    public CombinedSemanticResult {
        hot = hot.stream().map(Map::copyOf).toList();
    }

    public CombinedSemanticResult(SemanticResult historical, List<Map<String, Object>> hot) {
        this(historical, hot, null, null, HotQueryResult.Consistency.UNAVAILABLE);
    }

    public CombinedSemanticResult(SemanticResult historical, HotQueryResult hotResult) {
        this(historical, hotResult.rows(), hotResult.observedAt(), hotResult.latestEventAt(), hotResult.consistency());
    }
}
