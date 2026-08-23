package com.comsatel.cl2.reporting.semantic;

import java.util.List;

public final class SemanticModelRegistry {
    public List<SemanticMetric> metrics(int version) {
        return switch (version) {
            case 1 -> List.of(new SemanticMetric("distance.total"));
            case 2 -> List.of(new SemanticMetric("distance.total"), new SemanticMetric("distance.averageDaily"));
            case 3 -> List.of(new SemanticMetric("distance.total"), new SemanticMetric("distance.averageDaily"));
            default -> throw new IllegalArgumentException("Unsupported semantic model version: " + version);
        };
    }

    public boolean isDeprecated(int version, String metricId) {
        return version >= 3 && metricId.equals("distance.total");
    }

    public void validate(ReportDefinition report) {
        var supported = metrics(report.semanticVersion()).stream().map(SemanticMetric::id).toList();
        report.metrics().forEach(metric -> {
            if (!supported.contains(metric.id())) {
                throw new IllegalArgumentException("Metric is not available in semantic model v" + report.semanticVersion() + ": " + metric.id());
            }
        });
    }
}
