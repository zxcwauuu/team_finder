package com.teamfinder.notification;

import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

@Entity
@Table(name = "notifications")
class NotificationEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long recipientId;
    @Enumerated(EnumType.STRING)
    private NotificationType type;
    private String projectTitle;
    private String actorName;
    private String memberName;
    private String reason;
    private Instant createdAt;
    private boolean isRead;
    private Long subjectUserId;

    protected NotificationEntity() {
    }

    NotificationEntity(Long recipientId, NotificationType type, String projectTitle, String actorName,
                       String memberName, String reason, Instant createdAt, Long subjectUserId) {
        this.recipientId = recipientId;
        this.type = type;
        this.projectTitle = projectTitle;
        this.actorName = actorName;
        this.memberName = memberName;
        this.reason = reason;
        this.createdAt = createdAt;
        this.isRead = false;
        this.subjectUserId = subjectUserId;
    }

    NotificationResponse toResponse() {
        var forSelf = subjectUserId != null && subjectUserId.equals(recipientId);
        return new NotificationResponse(id, type, projectTitle, actorName, memberName, reason, createdAt, isRead, forSelf);
    }
}
