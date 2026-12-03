package com.teamfinder.notification;

import java.time.Instant;

public record NotificationResponse(Long id, NotificationType type, String projectTitle, String actorName,
                                   String memberName, String reason, Instant createdAt,
                                   boolean read, boolean forSelf) {
}
