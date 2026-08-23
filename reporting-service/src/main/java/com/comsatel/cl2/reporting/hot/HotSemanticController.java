package com.comsatel.cl2.reporting.hot;

import com.comsatel.cl2.reporting.security.SecurityContextResolver;
import com.comsatel.cl2.reporting.semantic.SemanticProvider;
import com.comsatel.cl2.reporting.semantic.SemanticQuery;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/semantic")
public class HotSemanticController {
    private final SemanticProvider semanticProvider;
    private final HotQueryClient hotQueryClient;
    private final SecurityContextResolver securityContextResolver;

    public HotSemanticController(SemanticProvider semanticProvider, HotQueryClient hotQueryClient,
                                 SecurityContextResolver securityContextResolver) {
        this.semanticProvider = semanticProvider;
        this.hotQueryClient = hotQueryClient;
        this.securityContextResolver = securityContextResolver;
    }

    @PostMapping("/query-with-hot")
    public CombinedSemanticResult queryWithHot(@RequestBody SemanticQuery query, @AuthenticationPrincipal Jwt jwt) {
        var context = securityContextResolver.resolve(jwt);
        var historical = semanticProvider.execute(query, context);
        var hot = hotQueryClient.averageSpeedByUnitResult(context);
        return new CombinedSemanticResult(historical, hot);
    }
}
