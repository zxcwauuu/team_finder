package com.teamfinder.auth;

@FunctionalInterface
public interface VerificationEmailSender {
    void sendVerificationCode(String email, String code, long ttlMinutes);
}
