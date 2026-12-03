package com.teamfinder.notification;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
public class NotificationController {
    private final NotificationStore store;

    NotificationController(NotificationStore store) {
        this.store = store;
    }

    @GetMapping("/api/users/me/notifications")
    public List<NotificationResponse> getNotifications(Authentication authentication) {
        return store.findForRecipient(Long.valueOf(authentication.getName()));
    }

    @GetMapping("/api/users/me/notifications/unread-count")
    public Map<String, Long> getUnreadCount(Authentication authentication) {
        return Map.of("count", store.countUnread(Long.valueOf(authentication.getName())));
    }

    @PostMapping("/api/users/me/notifications/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void markAllRead(Authentication authentication) {
        store.markAllRead(Long.valueOf(authentication.getName()));
    }
}
