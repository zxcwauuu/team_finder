package com.teamfinder.auth;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

@Entity
@Table(name = "pending_registrations")
public class PendingRegistrationEntity {
    @Id
    @Column(nullable = false, length = 320)
    private String email;

    @Column(name = "password_hash", nullable = false)
    private String passwordHash;

    @Column(name = "display_name", nullable = false)
    private String displayName;

    @Column(name = "code_hash", nullable = false)
    private String codeHash;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "resend_available_at", nullable = false)
    private Instant resendAvailableAt;

    @Column(nullable = false)
    private int attempts;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected PendingRegistrationEntity() {
    }

    public PendingRegistrationEntity(
            String email,
            String passwordHash,
            String displayName,
            String codeHash,
            Instant expiresAt,
            Instant resendAvailableAt,
            Instant createdAt) {
        this.email = email;
        this.passwordHash = passwordHash;
        this.displayName = displayName;
        this.codeHash = codeHash;
        this.expiresAt = expiresAt;
        this.resendAvailableAt = resendAvailableAt;
        this.attempts = 0;
        this.createdAt = createdAt;
    }

    public String getEmail() {
        return email;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public String getDisplayName() {
        return displayName;
    }

    public String getCodeHash() {
        return codeHash;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getResendAvailableAt() {
        return resendAvailableAt;
    }

    public int getAttempts() {
        return attempts;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void updateRegistration(
            String passwordHash,
            String displayName,
            String codeHash,
            Instant expiresAt,
            Instant resendAvailableAt) {
        this.passwordHash = passwordHash;
        this.displayName = displayName;
        this.codeHash = codeHash;
        this.expiresAt = expiresAt;
        this.resendAvailableAt = resendAvailableAt;
        this.attempts = 0;
    }

    public void refreshCode(String codeHash, Instant expiresAt, Instant resendAvailableAt) {
        this.codeHash = codeHash;
        this.expiresAt = expiresAt;
        this.resendAvailableAt = resendAvailableAt;
        this.attempts = 0;
    }

    public void restore(
            String passwordHash,
            String displayName,
            String codeHash,
            Instant expiresAt,
            Instant resendAvailableAt,
            int attempts) {
        this.passwordHash = passwordHash;
        this.displayName = displayName;
        this.codeHash = codeHash;
        this.expiresAt = expiresAt;
        this.resendAvailableAt = resendAvailableAt;
        this.attempts = attempts;
    }
}
