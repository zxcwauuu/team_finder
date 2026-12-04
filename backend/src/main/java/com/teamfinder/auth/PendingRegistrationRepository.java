package com.teamfinder.auth;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;

public interface PendingRegistrationRepository extends JpaRepository<PendingRegistrationEntity, String> {
    @Modifying
    @Transactional
    @Query("update PendingRegistrationEntity p set p.attempts = p.attempts + 1 where p.email = :email")
    int incrementAttempts(@Param("email") String email);

    @Modifying
    @Transactional
    void deleteByExpiresAtBefore(Instant now);
}
