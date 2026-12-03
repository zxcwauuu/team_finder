package com.teamfinder.auth;

import com.teamfinder.user.UserEntity;
import com.teamfinder.user.UserRepository;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.Arrays;
import java.util.List;

@Service
public class AuthService {
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final SecretKey signingKey;

    public AuthService(UserRepository userRepository, PasswordEncoder passwordEncoder,
                       @Value("${security.jwt.secret}") String secret) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.signingKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
    }

    public AuthResponse register(RegisterRequest request) {
        var email = normalizeEmail(request.email());
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }
        try {
            var user = userRepository.saveAndFlush(new UserEntity(
                    email, passwordEncoder.encode(request.password()), request.displayName().trim()));
            return responseFor(user);
        } catch (DataIntegrityViolationException exception) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }
    }

    public AuthResponse login(LoginRequest request) {
        var user = userRepository.findByEmailIgnoreCase(normalizeEmail(request.email()))
                .orElseThrow(() -> new BadCredentialsException("Неверный email или пароль"));
        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new BadCredentialsException("Неверный email или пароль");
        }
        return responseFor(user);
    }

    private AuthResponse responseFor(UserEntity user) {
        var now = Instant.now();
        var token = Jwts.builder()
                .subject(user.getId().toString())
                .claim("email", user.getEmail())
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(7, ChronoUnit.DAYS)))
                .signWith(signingKey)
                .compact();
        return new AuthResponse(token, userResponse(user));
    }

    public UserResponse userResponse(UserEntity user) {
        var skills = user.getSkills().isBlank()
                ? List.<String>of()
                : Arrays.stream(user.getSkills().split(","))
                        .map(String::trim)
                        .filter(skill -> !skill.isBlank())
                        .toList();
        return new UserResponse(user.getId(), user.getEmail(), user.getDisplayName(),
                user.getAbout(), skills, user.getContacts());
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase();
    }
}
