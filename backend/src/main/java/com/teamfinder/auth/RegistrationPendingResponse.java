package com.teamfinder.auth;

public record RegistrationPendingResponse(
        String email,
        long resendAfterSeconds,
        long expiresInSeconds
) {
}
