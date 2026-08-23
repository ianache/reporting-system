package com.comsatel.cl2.reporting.cube;

import java.util.List;

public record CubeQuery(
        List<String> measures,
        List<String> dimensions,
        List<CubeFilter> filters
) {
    public CubeQuery {
        measures = List.copyOf(measures);
        dimensions = List.copyOf(dimensions);
        filters = List.copyOf(filters);
    }
}
