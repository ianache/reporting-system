package com.comsatel.cl2.reporting.semantic;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;

class SemanticProviderContractTest {
    private final SemanticProvider provider = new MockSemanticProvider();
    private final ReportingSecurityContext security = new ReportingSecurityContext(
            "TENANT-A", "USER-1", Set.of("REPORT_VIEWER"), Set.of(), Set.of(), Set.of());

    @Test
    void exposesTheCanonicalDatasetAndExecutesAQuery() {
        var query = new SemanticQuery(
                "vehicleActivity",
                List.of(new SemanticDimension("unit.id")),
                List.of(new SemanticMetric("distance.total")),
                List.of(),
                List.of()
        );

        assertThat(provider.getDatasets()).extracting(SemanticDataset::id)
                .contains("vehicleActivity");
        assertThat(provider.getDataset("vehicleActivity")).isPresent();

        provider.validate(query, security);
        var result = provider.execute(query, security);

        assertThat(result.rows()).isNotEmpty();
        assertThat(result.rows()).allSatisfy(row -> assertThat(row).containsKey("unit.id"));
    }
}
