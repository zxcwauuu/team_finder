package com.teamfinder.notification;

import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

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
}
