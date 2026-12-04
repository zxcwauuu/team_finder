package com.teamfinder.auth;

import com.teamfinder.user.UserEntity;
import com.teamfinder.user.UserRepository;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Arrays;
import java.util.Date;
import java.util.List;
import java.util.Locale;

@Service
public class AuthService {
    private static final Logger log = LoggerFactory.getLogger(AuthService.class);

    private final UserRepository userRepository;
    private final PendingRegistrationRepository pendingRegistrationRepository;
    private final PasswordEncoder passwordEncoder;
    private final VerificationEmailSender verificationEmailSender;
    private final DailyEmailQuota dailyEmailQuota;
    private final TransactionTemplate transactionTemplate;
    private final SecretKey signingKey;
    private final long codeTtlSeconds;
    private final long resendCooldownSeconds;
    private final int maxVerifyAttempts;
    private final SecureRandom secureRandom = new SecureRandom();

    public AuthService(
            UserRepository userRepository,
            PendingRegistrationRepository pendingRegistrationRepository,
            PasswordEncoder passwordEncoder,
            VerificationEmailSender verificationEmailSender,
            DailyEmailQuota dailyEmailQuota,
            TransactionTemplate transactionTemplate,
            @Value("${security.jwt.secret}") String secret,
            @Value("${app.mail.code-ttl-seconds:600}") long codeTtlSeconds,
            @Value("${app.mail.resend-cooldown-seconds:60}") long resendCooldownSeconds,
            @Value("${app.mail.max-verify-attempts:5}") int maxVerifyAttempts) {
        this.userRepository = userRepository;
        this.pendingRegistrationRepository = pendingRegistrationRepository;
        this.passwordEncoder = passwordEncoder;
        this.verificationEmailSender = verificationEmailSender;
        this.dailyEmailQuota = dailyEmailQuota;
        this.transactionTemplate = transactionTemplate;
        this.signingKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.codeTtlSeconds = Math.max(60, codeTtlSeconds);
        this.resendCooldownSeconds = Math.max(1, resendCooldownSeconds);
        this.maxVerifyAttempts = Math.max(1, maxVerifyAttempts);
    }

    public RegistrationPendingResponse register(RegisterRequest request) {
        var now = Instant.now();
        var email = normalizeEmail(request.email());
        pendingRegistrationRepository.deleteByExpiresAtBefore(now);

        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }

        var existingOpt = pendingRegistrationRepository.findById(email);
        if (existingOpt.isPresent()) {
            var existing = existingOpt.get();
            if (now.isBefore(existing.getResendAvailableAt())) {
                var waitSeconds = secondsUntil(now, existing.getResendAvailableAt());
                throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                        "Код уже отправлен. Повторная отправка возможна через " + waitSeconds + " сек.");
            }
        }

        if (!dailyEmailQuota.tryAcquire()) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Достигнут дневной лимит регистраций. Попробуй завтра.");
        }

        var code = generateVerificationCode();
        var passwordHash = passwordEncoder.encode(request.password());
        var displayName = request.displayName().trim();
        var codeHash = passwordEncoder.encode(code);
        var expiresAt = now.plusSeconds(codeTtlSeconds);
        var resendAvailableAt = now.plusSeconds(resendCooldownSeconds);

        boolean hadExisting = existingOpt.isPresent();
        String prevPasswordHash = null;
        String prevDisplayName = null;
        String prevCodeHash = null;
        Instant prevExpiresAt = null;
        Instant prevResendAvailableAt = null;
        int prevAttempts = 0;

        PendingRegistrationEntity entity;
        if (hadExisting) {
            entity = existingOpt.get();
            prevPasswordHash = entity.getPasswordHash();
            prevDisplayName = entity.getDisplayName();
            prevCodeHash = entity.getCodeHash();
            prevExpiresAt = entity.getExpiresAt();
            prevResendAvailableAt = entity.getResendAvailableAt();
            prevAttempts = entity.getAttempts();
            entity.updateRegistration(passwordHash, displayName, codeHash, expiresAt, resendAvailableAt);
        } else {
            entity = new PendingRegistrationEntity(
                    email, passwordHash, displayName, codeHash, expiresAt, resendAvailableAt, now);
        }

        try {
            entity = pendingRegistrationRepository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException exception) {
            dailyEmailQuota.release();
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Код уже отправлен. Попробуй позже.");
        }

        try {
            verificationEmailSender.sendVerificationCode(email, code, Math.max(1, codeTtlSeconds / 60));
        } catch (Exception exception) {
            log.warn("Failed to send verification email: {}", exception.getMessage());
            dailyEmailQuota.release();
            if (hadExisting) {
                entity.restore(prevPasswordHash, prevDisplayName, prevCodeHash,
                        prevExpiresAt, prevResendAvailableAt, prevAttempts);
                pendingRegistrationRepository.saveAndFlush(entity);
            } else {
                pendingRegistrationRepository.deleteById(email);
            }
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Не удалось отправить письмо с кодом. Попробуй позже.");
        }

        return new RegistrationPendingResponse(email, resendCooldownSeconds, codeTtlSeconds);
    }

    public RegistrationPendingResponse resendRegistrationCode(ResendCodeRequest request) {
        var now = Instant.now();
        var email = normalizeEmail(request.email());

        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }

        var pending = pendingRegistrationRepository.findById(email)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST,
                        "Заявка на регистрацию не найдена или истекла. Заполни форму заново."));

        if (now.isAfter(pending.getExpiresAt())) {
            pendingRegistrationRepository.deleteById(email);
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Заявка на регистрацию не найдена или истекла. Заполни форму заново.");
        }

        if (now.isBefore(pending.getResendAvailableAt())) {
            var waitSeconds = secondsUntil(now, pending.getResendAvailableAt());
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Повторная отправка возможна через " + waitSeconds + " сек.");
        }

        if (!dailyEmailQuota.tryAcquire()) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Достигнут дневной лимит регистраций. Попробуй завтра.");
        }

        var prevPasswordHash = pending.getPasswordHash();
        var prevDisplayName = pending.getDisplayName();
        var prevCodeHash = pending.getCodeHash();
        var prevExpiresAt = pending.getExpiresAt();
        var prevResendAvailableAt = pending.getResendAvailableAt();
        var prevAttempts = pending.getAttempts();

        var code = generateVerificationCode();
        var codeHash = passwordEncoder.encode(code);
        var expiresAt = now.plusSeconds(codeTtlSeconds);
        var resendAvailableAt = now.plusSeconds(resendCooldownSeconds);

        pending.refreshCode(codeHash, expiresAt, resendAvailableAt);
        pending = pendingRegistrationRepository.saveAndFlush(pending);

        try {
            verificationEmailSender.sendVerificationCode(email, code, Math.max(1, codeTtlSeconds / 60));
        } catch (Exception exception) {
            log.warn("Failed to resend verification email: {}", exception.getMessage());
            dailyEmailQuota.release();
            pending.restore(prevPasswordHash, prevDisplayName, prevCodeHash,
                    prevExpiresAt, prevResendAvailableAt, prevAttempts);
            pendingRegistrationRepository.saveAndFlush(pending);
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Не удалось отправить письмо с кодом. Попробуй позже.");
        }

        return new RegistrationPendingResponse(email, resendCooldownSeconds, codeTtlSeconds);
    }

    public AuthResponse verifyRegistration(VerifyRegistrationRequest request) {
        var now = Instant.now();
        var email = normalizeEmail(request.email());
        var code = request.code().trim();

        if (userRepository.existsByEmailIgnoreCase(email)) {
            pendingRegistrationRepository.deleteById(email);
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }

        var pending = pendingRegistrationRepository.findById(email).orElse(null);
        if (pending == null) {
            if (userRepository.existsByEmailIgnoreCase(email)) {
                throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
            }
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Код не найден или истёк. Запроси регистрацию заново.");
        }

        if (now.isAfter(pending.getExpiresAt())) {
            pendingRegistrationRepository.deleteById(email);
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Срок действия кода истёк. Заполни регистрацию заново.");
        }

        if (pending.getAttempts() >= maxVerifyAttempts) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                    "Превышено число попыток. Запроси новый код.");
        }

        if (!passwordEncoder.matches(code, pending.getCodeHash())) {
            pendingRegistrationRepository.incrementAttempts(email);
            if (pending.getAttempts() + 1 >= maxVerifyAttempts) {
                throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                        "Превышено число попыток. Запроси новый код.");
            }
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Неверный код подтверждения");
        }

        UserEntity user;
        try {
            user = transactionTemplate.execute(status -> {
                var created = userRepository.saveAndFlush(
                        new UserEntity(email, pending.getPasswordHash(), pending.getDisplayName()));
                pendingRegistrationRepository.deleteById(email);
                return created;
            });
        } catch (DataIntegrityViolationException exception) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email уже зарегистрирован");
        }

        return responseFor(user);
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

    private String generateVerificationCode() {
        return String.format(Locale.ROOT, "%06d", secureRandom.nextInt(1_000_000));
    }

    private long secondsUntil(Instant now, Instant target) {
        long millis = Duration.between(now, target).toMillis();
        return Math.max(1, (long) Math.ceil(millis / 1000.0));
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }
}
