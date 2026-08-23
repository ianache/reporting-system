package com.comsatel.cl2.reporting.semantic;

import com.comsatel.cl2.reporting.security.SecurityContextResolver;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import io.micrometer.tracing.Tracer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;

@RestController
@RequestMapping("/api/v1/semantic")
public class SemanticQueryController {
    private final SemanticProvider provider;
    private final SecurityContextResolver securityContextResolver;
    private final MeterRegistry meterRegistry;
    private final Tracer tracer;

    public SemanticQueryController(SemanticProvider provider, SecurityContextResolver securityContextResolver,
                                   MeterRegistry meterRegistry, Tracer tracer) {
        this.provider = provider;
        this.securityContextResolver = securityContextResolver;
        this.meterRegistry = meterRegistry;
        this.tracer = tracer;
    }

    @PostMapping("/query")
    public SemanticResult query(@RequestBody SemanticQuery query, @AuthenticationPrincipal Jwt jwt) {
        var context = securityContextResolver.resolve(jwt);
        var queryHash = queryHash(query);
        var span = tracer.currentSpan();
        if (span != null) {
            span.tag("semantic.dataset", query.dataset());
            span.tag("tenant_id", context.tenantId());
            span.tag("query_hash", queryHash);
            span.tag("cube.provider", "cube-core");
        }
        var sample = Timer.start(meterRegistry);
        try {
            var result = provider.execute(query, context);
            sample.stop(Timer.builder("reporting_semantic_query_duration")
                    .description("Semantic query duration")
                    .tags("dataset", query.dataset(), "tenant_id", context.tenantId(), "query_hash", queryHash, "status", "success")
                    .register(meterRegistry));
            meterRegistry.counter("reporting_semantic_query_total", "dataset", query.dataset(),
                    "tenant_id", context.tenantId(), "query_hash", queryHash, "status", "success").increment();
            return result;
        } catch (RuntimeException exception) {
            sample.stop(Timer.builder("reporting_semantic_query_duration")
                    .description("Semantic query duration")
                    .tags("dataset", query.dataset(), "tenant_id", context.tenantId(), "query_hash", queryHash, "status", "error")
                    .register(meterRegistry));
            meterRegistry.counter("reporting_semantic_query_total", "dataset", query.dataset(),
                    "tenant_id", context.tenantId(), "query_hash", queryHash, "status", "error").increment();
            throw exception;
        }
    }

    private String queryHash(SemanticQuery query) {
        try {
            var digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(query.toString().getBytes(StandardCharsets.UTF_8))).substring(0, 16);
        } catch (java.security.NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }
}
