package com.comsatel.cl2.reporting;

import com.comsatel.cl2.reporting.cube.CubeQueryMapper;
import com.comsatel.cl2.reporting.cube.CubeSemanticProvider;
import com.comsatel.cl2.reporting.cube.HttpCubeClient;
import com.comsatel.cl2.reporting.semantic.SemanticProvider;
import com.comsatel.cl2.reporting.hot.HotQueryClient;
import com.comsatel.cl2.reporting.operations.ConfiguredTenantRegistry;
import com.comsatel.cl2.reporting.operations.TenantRegistry;
import com.comsatel.cl2.reporting.security.SecurityContextResolver;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.tracing.Tracer;

@Configuration
public class ReportingConfiguration {
    @Bean
    TenantRegistry tenantRegistry(@Value("${app.reporting.tenant-ids}") String tenantIds) {
        return new ConfiguredTenantRegistry(tenantIds);
    }

    @Bean
    SecurityContextResolver securityContextResolver() {
        return new SecurityContextResolver();
    }

    @Bean
    SemanticProvider semanticProvider(
            @Value("${app.cube.base-url:http://localhost:4000}") String baseUrl,
            @Value("${app.cube.api-secret:phase0-secret}") String apiSecret,
            Tracer tracer,
            MeterRegistry meterRegistry) {
        return new CubeSemanticProvider(new HttpCubeClient(baseUrl, apiSecret, tracer, meterRegistry), new CubeQueryMapper());
    }

    @Bean
    HotQueryClient hotQueryClient(
            @Value("${app.hot.base-url:http://localhost:8123}") String baseUrl,
            @Value("${app.hot.user:poc}") String user,
            @Value("${app.hot.password:phase0-secret}") String password,
            @Value("${app.hot.max-age-seconds:300}") long maxAgeSeconds) {
        return new HotQueryClient(baseUrl, user, password, java.time.Duration.ofSeconds(maxAgeSeconds));
    }
}
