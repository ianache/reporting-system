package com.comsatel.cl2.reporting.hot;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Objects;

public record HotQueryResult(
        List<Map<String, Object>> rows,
        Instant observedAt,
        Instant latestEventAt,
        Consistency consistency
) {
    public HotQueryResult {
        rows = rows.stream().map(Map::copyOf).toList();
        observedAt = Objects.requireNonNull(observedAt, "observedAt");
        consistency = Objects.requireNonNull(consistency, "consistency");
    }

    public enum Consistency {
        CURRENT,
        STALE,
        UNAVAILABLE
    }
}
