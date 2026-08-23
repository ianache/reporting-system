package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.cube.StorageUnavailableException;
import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class HotQueryClient {
    private final String baseUrl;
    private final String user;
    private final String password;
    private final HttpClient httpClient = HttpClient.newHttpClient();
    private final ObjectMapper objectMapper = new ObjectMapper();

    public HotQueryClient(String baseUrl, String user, String password) {
        this.baseUrl = baseUrl.replaceAll("/$", "");
        this.user = user;
        this.password = password;
    }

    public List<Map<String, Object>> averageSpeedByUnit(ReportingSecurityContext context) {
        var tenant = context.tenantId().replace("'", "''");
        var sql = "SELECT tenant_id, unit_id, avg(speed) AS avg_speed " +
                "FROM hot.recent_location_events WHERE tenant_id = '" + tenant + "' " +
                "GROUP BY tenant_id, unit_id FORMAT JSON";
        try {
            var request = HttpRequest.newBuilder(URI.create(baseUrl + "/?query=" +
                            URLEncoder.encode(sql, StandardCharsets.UTF_8)))
                    .header("X-ClickHouse-User", user)
                    .header("X-ClickHouse-Key", password)
                    .timeout(Duration.ofSeconds(5))
                    .GET()
                    .build();
            var response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() / 100 != 2) {
                throw new StorageUnavailableException("HOT store returned HTTP " + response.statusCode(), null);
            }
            return parseRows(response.body());
        } catch (StorageUnavailableException exception) {
            throw exception;
        } catch (IOException exception) {
            throw new StorageUnavailableException("HOT store is unavailable", exception);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new StorageUnavailableException("HOT request was interrupted", exception);
        }
    }

    private List<Map<String, Object>> parseRows(String body) throws IOException {
        var rows = new ArrayList<Map<String, Object>>();
        JsonNode data = objectMapper.readTree(body).path("data");
        data.forEach(row -> {
            var mapped = new LinkedHashMap<String, Object>();
            mapped.put("tenant.id", row.path("tenant_id").asText());
            mapped.put("unit.id", row.path("unit_id").asText());
            mapped.put("speed.average", row.path("avg_speed").asDouble());
            rows.add(mapped);
        });
        return List.copyOf(rows);
    }
}
