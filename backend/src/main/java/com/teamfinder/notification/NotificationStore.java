package com.teamfinder.notification;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Collection;
import java.util.List;

import static org.springframework.transaction.annotation.Propagation.MANDATORY;

@Service
public class NotificationStore {
    private final NotificationRepository repository;

    NotificationStore(NotificationRepository repository) {
        this.repository = repository;
    }

    @Transactional(readOnly = true)
    List<NotificationResponse> findForRecipient(Long recipientId) {
        return repository.findByRecipientIdOrderByCreatedAtDescIdDesc(recipientId).stream()
                .map(NotificationEntity::toResponse).toList();
    }

    @Transactional(readOnly = true)
    long countUnread(Long recipientId) {
        return repository.countByRecipientIdAndIsReadFalse(recipientId);
    }

    @Transactional
    void markAllRead(Long recipientId) {
        repository.markAllRead(recipientId);
    }

    @Transactional(propagation = MANDATORY)
    public void send(Collection<Long> recipients, NotificationType type, String projectTitle, String actorName,
                     String memberName, String reason) {
        send(recipients, type, projectTitle, actorName, memberName, reason, null);
    }

    @Transactional(propagation = MANDATORY)
    public void send(Collection<Long> recipients, NotificationType type, String projectTitle, String actorName,
                     String memberName, String reason, Long subjectUserId) {
        if (recipients.isEmpty()) return;
        var createdAt = Instant.now();
        repository.saveAll(recipients.stream()
                .map(id -> new NotificationEntity(id, type, projectTitle, actorName, memberName, reason, createdAt, subjectUserId))
                .toList());
    }
}
