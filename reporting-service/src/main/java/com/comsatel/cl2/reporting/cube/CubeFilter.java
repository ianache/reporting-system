package com.comsatel.cl2.reporting.cube;

import java.util.List;

public record CubeFilter(String member, String operator, List<String> values) {
    public CubeFilter {
        values = List.copyOf(values);
    }
}
