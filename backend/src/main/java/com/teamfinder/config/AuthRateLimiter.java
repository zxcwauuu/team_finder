package com.teamfinder.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

@Component
public class AuthRateLimiter implements HandlerInterceptor {
    private static final int MAX_TRACKED_IPS = 1000;

    private final ObjectMapper objectMapper;
    private final int maxRequests;
    private final long windowNanos;
    private final ConcurrentHashMap<String, Deque<Long>> buckets = new ConcurrentHashMap<>();

    public AuthRateLimiter(
            ObjectMapper objectMapper,
            @Value("${security.rate-limit.auth-max-requests:20}") int maxRequests,
            @Value("${security.rate-limit.auth-window-seconds:60}") long windowSeconds) {
        this.objectMapper = objectMapper;
        this.maxRequests = Math.max(1, maxRequests);
        this.windowNanos = TimeUnit.SECONDS.toNanos(Math.max(1, windowSeconds));
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler)
            throws IOException {
        if (HttpMethod.OPTIONS.matches(request.getMethod())) {
            return true;
        }
        long now = System.nanoTime();
        if (buckets.size() > MAX_TRACKED_IPS) {
            pruneStale(now);
        }
        String key = request.getRemoteAddr() != null ? request.getRemoteAddr() : "unknown";
        Deque<Long> timestamps = buckets.computeIfAbsent(key, ignored -> new ArrayDeque<>());
        synchronized (timestamps) {
            while (!timestamps.isEmpty() && now - timestamps.peekFirst() >= windowNanos) {
                timestamps.removeFirst();
            }
            if (timestamps.size() >= maxRequests) {
                response.setStatus(HttpStatus.TOO_MANY_REQUESTS.value());
                response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                response.setCharacterEncoding(StandardCharsets.UTF_8.name());
                objectMapper.writeValue(response.getWriter(),
                        Map.of("message", "Слишком много попыток. Попробуй позже."));
                return false;
            }
            timestamps.addLast(now);
            return true;
        }
    }

    public void reset() {
        buckets.clear();
    }

    private void pruneStale(long now) {
        buckets.entrySet().removeIf(entry -> {
            Deque<Long> queue = entry.getValue();
            synchronized (queue) {
                while (!queue.isEmpty() && now - queue.peekFirst() >= windowNanos) {
                    queue.removeFirst();
                }
                return queue.isEmpty();
            }
        });
    }
}
