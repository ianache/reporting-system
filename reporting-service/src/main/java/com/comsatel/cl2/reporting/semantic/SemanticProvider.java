package com.comsatel.cl2.reporting.semantic;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;

import java.util.List;
import java.util.Optional;

public interface SemanticProvider {
    List<SemanticDataset> getDatasets();

    Optional<SemanticDataset> getDataset(String id);

    void validate(SemanticQuery query, ReportingSecurityContext securityContext);

    SemanticResult execute(SemanticQuery query, ReportingSecurityContext securityContext);

    String explain(SemanticQuery query, ReportingSecurityContext securityContext);
}
