package com.teamfinder.auth;

import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.context.PropertyPlaceholderAutoConfiguration;
import org.springframework.boot.test.context.ConfigDataApplicationContextInitializer;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.core.env.StandardEnvironment;

import static org.assertj.core.api.Assertions.assertThat;

class MailConfigurationTest {
    private final ApplicationContextRunner contextRunner = new ApplicationContextRunner()
            .withInitializer(context -> {
                var sources = context.getEnvironment().getPropertySources();
                sources.remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME);
                sources.remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
                new ConfigDataApplicationContextInitializer().initialize(context);
            })
            .withPropertyValues("spring.config.location=classpath:/application.yml")
            .withConfiguration(AutoConfigurations.of(PropertyPlaceholderAutoConfiguration.class))
            .withUserConfiguration(MailConfig.class);

    @Test
    void failsStartupInSmtpModeWithoutCredentials() {
        contextRunner.run(context -> assertThat(context.getStartupFailure())
                .rootCause()
                .hasMessageContaining("SMTP configuration is incomplete"));
    }

    @Test
    void configuresStartTlsOnPort587() {
        contextRunner.withPropertyValues(
                        "MAIL_MODE=smtp",
                        "SMTP_HOST=smtp.gmail.com",
                        "SMTP_PORT=587",
                        "SMTP_USERNAME=teamfinder@gmail.com",
                        "SMTP_PASSWORD=abcdefghijklmnop")
                .run(context -> {
                    assertThat(context).hasSingleBean(VerificationEmailSender.class);
                    var sender = (SmtpVerificationEmailSender) context.getBean(VerificationEmailSender.class);
                    var props = sender.getMailSender().getJavaMailProperties();
                    assertThat(sender.getMailSender().getPort()).isEqualTo(587);
                    assertThat(props.getProperty("mail.smtp.starttls.enable")).isEqualTo("true");
                    assertThat(props.getProperty("mail.smtp.ssl.enable")).isEqualTo("false");
                    assertThat(sender.getFromAddress()).isEqualTo("TeamFinder <teamfinder@gmail.com>");
                });
    }

    @Test
    void configuresSslOnPort465() {
        contextRunner.withPropertyValues(
                        "MAIL_MODE=smtp",
                        "SMTP_HOST=smtp.gmail.com",
                        "SMTP_PORT=465",
                        "SMTP_USERNAME=teamfinder@gmail.com",
                        "SMTP_PASSWORD=abcdefghijklmnop",
                        "MAIL_FROM=Custom <teamfinder@gmail.com>")
                .run(context -> {
                    assertThat(context).hasSingleBean(VerificationEmailSender.class);
                    var sender = (SmtpVerificationEmailSender) context.getBean(VerificationEmailSender.class);
                    var props = sender.getMailSender().getJavaMailProperties();
                    assertThat(sender.getMailSender().getPort()).isEqualTo(465);
                    assertThat(props.getProperty("mail.smtp.ssl.enable")).isEqualTo("true");
                    assertThat(props.getProperty("mail.smtp.starttls.enable")).isEqualTo("false");
                    assertThat(sender.getFromAddress()).isEqualTo("Custom <teamfinder@gmail.com>");
                });
    }

    @Test
    void startsInLogModeWithoutSmtpCredentials() {
        contextRunner.withPropertyValues("MAIL_MODE=log")
                .run(context -> {
                    assertThat(context).hasSingleBean(VerificationEmailSender.class);
                    assertThat(context.getBean(VerificationEmailSender.class))
                            .isNotInstanceOf(SmtpVerificationEmailSender.class);
                });
    }
}
