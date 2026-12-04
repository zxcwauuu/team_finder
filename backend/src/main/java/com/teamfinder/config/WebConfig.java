package com.teamfinder.config;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.CorsRegistry;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.util.Arrays;

@Configuration
public class WebConfig implements WebMvcConfigurer {
    private final String[] allowedOriginPatterns;
    private final ObjectProvider<AuthRateLimiter> authRateLimiter;

    public WebConfig(
            @Value("${security.cors.allowed-origins:http://localhost:*,http://127.0.0.1:*}") String allowedOrigins,
            ObjectProvider<AuthRateLimiter> authRateLimiter) {
        this.allowedOriginPatterns = Arrays.stream(allowedOrigins.split(","))
                .map(String::trim)
                .filter(origin -> !origin.isEmpty())
                .toArray(String[]::new);
        this.authRateLimiter = authRateLimiter;
    }

    @Override
    public void addCorsMappings(CorsRegistry registry) {
        registry.addMapping("/api/**")
                .allowedOriginPatterns(allowedOriginPatterns)
                .allowedMethods("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS");
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        AuthRateLimiter limiter = authRateLimiter.getIfAvailable();
        if (limiter != null) {
            registry.addInterceptor(limiter)
                    .addPathPatterns(
                            "/api/auth/login",
                            "/api/auth/register",
                            "/api/auth/register/verify",
                            "/api/auth/register/resend");
        }
    }
}
