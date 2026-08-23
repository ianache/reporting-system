package com.comsatel.cl2.reporting.semantic;

import java.util.List;

public record ReportDefinition(String id, int semanticVersion, String dataset, List<SemanticMetric> metrics) {
    public ReportDefinition {
        metrics = List.copyOf(metrics);
    }
}
