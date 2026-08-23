package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.semantic.FilterOperator;
import com.comsatel.cl2.reporting.semantic.SemanticFilter;
import com.comsatel.cl2.reporting.semantic.SemanticMetric;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;

import java.util.List;

public final class CubeQueryMapper {
    public CubeQuery toCubeQuery(SemanticQuery query) {
        var alertTypeGrain = query.dimensions().stream().anyMatch(dimension -> dimension.id().equals("alert.type"))
                || query.filters().stream().anyMatch(filter -> filter.field().equals("alert.type"));
        return new CubeQuery(
                query.metrics().stream().map(metric -> mapMetric(metric, alertTypeGrain)).toList(),
                query.dimensions().stream().map(dimension -> mapMember(dimension.id())).toList(),
                query.filters().stream().map(this::mapFilter).toList()
        );
    }

    private String mapMetric(SemanticMetric metric, boolean alertTypeGrain) {
        return switch (metric.id()) {
            case "distance.total" -> "unit_daily_activity.total_distance";
            case "speed.maximum" -> "unit_daily_activity.max_speed";
            case "speed.average" -> "unit_daily_activity.avg_speed";
            case "idle.total" -> "unit_daily_activity.idle_seconds";
            case "event.count" -> "unit_daily_activity.event_count";
            case "trip.count" -> "trip_summary.trip_count";
            case "alert.count" -> alertTypeGrain ? "alert_summary.alert_count" : "alert_daily_summary.alert_count";
            default -> throw new IllegalArgumentException("Unsupported semantic metric: " + metric.id());
        };
    }

    private String mapMember(String id) {
        return switch (id) {
            case "unit.id" -> "unit_daily_activity.unit_id";
            case "customer.id" -> "unit_daily_activity.customer_id";
            case "tenant.id" -> "unit_daily_activity.tenant_id";
            case "calendar.day" -> "unit_daily_activity.activity_date";
            case "calendar.date" -> "unit_daily_activity.activity_date";
            case "alert.type" -> "alert_summary.alert_type";
            case "speed.maximum" -> "unit_daily_activity.max_speed";
            case "speed.average" -> "unit_daily_activity.avg_speed";
            case "idle.total" -> "unit_daily_activity.idle_seconds";
            case "event.count" -> "unit_daily_activity.event_count";
            default -> throw new IllegalArgumentException("Unsupported semantic member: " + id);
        };
    }

    private CubeFilter mapFilter(SemanticFilter filter) {
        return new CubeFilter(mapMember(filter.field()), mapOperator(filter.operator()), filter.values());
    }

    private String mapOperator(FilterOperator operator) {
        return switch (operator) {
            case EQUALS -> "equals";
            case BETWEEN -> "inDateRange";
            case GREATER_THAN -> "gt";
            case LESS_THAN -> "lt";
        };
    }
}
