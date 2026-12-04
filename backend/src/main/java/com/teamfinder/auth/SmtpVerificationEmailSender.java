package com.teamfinder.auth;

import jakarta.mail.MessagingException;
import org.springframework.mail.MailPreparationException;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.mail.javamail.MimeMessageHelper;

import java.nio.charset.StandardCharsets;

public class SmtpVerificationEmailSender implements VerificationEmailSender {
    private final JavaMailSenderImpl mailSender;
    private final String fromAddress;

    public SmtpVerificationEmailSender(JavaMailSenderImpl mailSender, String fromAddress) {
        this.mailSender = mailSender;
        this.fromAddress = fromAddress;
    }

    @Override
    public void sendVerificationCode(String email, String code, long ttlMinutes) {
        try {
            var message = mailSender.createMimeMessage();
            var helper = new MimeMessageHelper(message, false, StandardCharsets.UTF_8.name());
            helper.setFrom(fromAddress);
            helper.setTo(email);
            helper.setSubject("Код подтверждения TeamFinder");
            helper.setText("""
                    Привет!

                    Твой код подтверждения для регистрации в TeamFinder: %s

                    Код действует %d минут. Если ты не запрашивал регистрацию, просто проигнорируй это письмо.
                    """.formatted(code, ttlMinutes), false);
            mailSender.send(message);
        } catch (MessagingException exception) {
            throw new MailPreparationException("Failed to prepare verification email", exception);
        }
    }

    JavaMailSenderImpl getMailSender() {
        return mailSender;
    }

    String getFromAddress() {
        return fromAddress;
    }
}
