package com.teamfinder.config;

import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.context.PropertyPlaceholderAutoConfiguration;
import org.springframework.boot.test.context.ConfigDataApplicationContextInitializer;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.core.env.StandardEnvironment;

import static org.assertj.core.api.Assertions.assertThat;

class JwtSecretConfigurationTest {
    private final ApplicationContextRunner contextRunner = new ApplicationContextRunner()
            .withInitializer(context -> {
                var sources = context.getEnvironment().getPropertySources();
                sources.remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME);
                sources.remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
                new ConfigDataApplicationContextInitializer().initialize(context);
            })
            .withPropertyValues("spring.config.location=classpath:/application.yml")
            .withConfiguration(AutoConfigurations.of(PropertyPlaceholderAutoConfiguration.class))
            .withUserConfiguration(JwtAuthenticationFilter.class);

    @Test
    void failsStartupWithoutJwtSecret() {
        contextRunner.run(context -> assertThat(context.getStartupFailure())
                .rootCause().hasMessageContaining("Could not resolve placeholder 'JWT_SECRET'"));
    }

    @Test
    void startsWithConfiguredJwtSecret() {
        contextRunner.withPropertyValues("JWT_SECRET=jwt-configuration-test-key-1234567890")
                .run(context -> assertThat(context).hasSingleBean(JwtAuthenticationFilter.class));
    }
}
