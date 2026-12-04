package com.teamfinder.auth;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.mail.javamail.JavaMailSenderImpl;

import java.nio.charset.StandardCharsets;
import java.util.Properties;

@Configuration
public class MailConfig {
    private static final Logger log = LoggerFactory.getLogger(MailConfig.class);

    @Bean
    @ConditionalOnProperty(name = "app.mail.mode", havingValue = "smtp", matchIfMissing = true)
    VerificationEmailSender smtpVerificationEmailSender(
            @Value("${app.mail.smtp.host:}") String host,
            @Value("${app.mail.smtp.port:587}") int port,
            @Value("${app.mail.smtp.username:}") String username,
            @Value("${app.mail.smtp.password:}") String password,
            @Value("${app.mail.from:}") String from) {
        if (host.isBlank() || username.isBlank() || password.isBlank()) {
            throw new IllegalStateException(
                    "SMTP configuration is incomplete: set SMTP_HOST, SMTP_USERNAME, and SMTP_PASSWORD "
                            + "(or set MAIL_MODE=log for local development)");
        }

        var mailSender = new JavaMailSenderImpl();
        mailSender.setHost(host.trim());
        mailSender.setPort(port);
        mailSender.setUsername(username.trim());
        mailSender.setPassword(password);
        mailSender.setDefaultEncoding(StandardCharsets.UTF_8.name());

        Properties props = mailSender.getJavaMailProperties();
        props.put("mail.transport.protocol", "smtp");
        props.put("mail.smtp.auth", "true");
        props.put("mail.smtp.connectiontimeout", "5000");
        props.put("mail.smtp.timeout", "5000");
        props.put("mail.smtp.writetimeout", "5000");
        if (port == 465) {
            props.put("mail.smtp.ssl.enable", "true");
            props.put("mail.smtp.ssl.checkserveridentity", "true");
            props.put("mail.smtp.starttls.enable", "false");
        } else {
            props.put("mail.smtp.starttls.enable", "true");
            props.put("mail.smtp.starttls.required", "true");
            props.put("mail.smtp.ssl.enable", "false");
        }

        var effectiveFrom = from.isBlank() ? "TeamFinder <" + username.trim() + ">" : from.trim();
        return new SmtpVerificationEmailSender(mailSender, effectiveFrom);
    }

    @Bean
    @ConditionalOnProperty(name = "app.mail.mode", havingValue = "log")
    VerificationEmailSender logVerificationEmailSender() {
        return (email, code, ttlMinutes) ->
                log.info("[DEV MAIL] Verification code for {} (valid {} min): {}", email, ttlMinutes, code);
    }
}
