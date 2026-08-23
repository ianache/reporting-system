package com.comsatel.cl2.reporting.cube;

import com.comsatel.cl2.reporting.security.ReportingSecurityContext;
import com.comsatel.cl2.reporting.semantic.SemanticResult;

@FunctionalInterface
public interface CubeClient {
    SemanticResult execute(CubeQuery query, ReportingSecurityContext securityContext);
}
