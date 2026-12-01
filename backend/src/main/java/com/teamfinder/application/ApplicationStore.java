package com.teamfinder.application;

import com.teamfinder.notification.NotificationStore;
import com.teamfinder.notification.NotificationType;
import com.teamfinder.project.ProjectEntity;
import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashSet;
import java.util.List;

@Service
@Transactional
public class ApplicationStore {
    private final ApplicationRepository repository;
    private final UserRepository userRepository;
    private final ProjectRepository projectRepository;
    private final NotificationStore notifications;

    public ApplicationStore(ApplicationRepository repository, UserRepository userRepository,
                            ProjectRepository projectRepository, NotificationStore notifications) {
        this.repository = repository;
        this.userRepository = userRepository;
        this.projectRepository = projectRepository;
        this.notifications = notifications;
    }

    public ApplicationResponse create(Long projectId, ApplicationRequest request, Long userId) {
        var project = projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        if (project.getOwner() == null || project.getOwner().getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
        if (repository.existsByProjectIdAndApplicantUserId(projectId, userId)) {
            throw new ApplicationConflictException("Ты уже подал заявку на этот проект");
        }
        if (project.isFull()) {
            throw new ApplicationConflictException("Команда набрана. Приём заявок закрыт.");
        }
        var user = userRepository.findById(userId).orElseThrow();
        var application = new ApplicationEntity(projectId, user, request.about(), request.skills(), "PENDING");
        application.setContacts(request.contacts().trim());
        repository.save(application);
        notifications.send(List.of(project.getOwner().getId()), NotificationType.APPLICATION_RECEIVED,
                project.getTitle(), user.getDisplayName(), null, null);
        return toResponse(application, "Заявка отправлена");
    }

    public List<ApplicationResponse> findAll() {
        return repository.findAll().stream().map(application -> toResponse(application, "")).toList();
    }

    public List<ApplicationResponse> findIncoming(Long userId) {
        return repository.findByProjectOwnerId(userId).stream()
                .map(application -> toResponse(application, "")).toList();
    }

    public List<ApplicationResponse> findOutgoing(Long userId) {
        return repository.findByApplicantUserId(userId).stream()
                .map(application -> toResponse(application, "")).toList();
    }

    @Transactional(readOnly = true)
    public List<TeamMemberResponse> findMembers(Long projectId, Long userId) {
        var project = projectRepository.findById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        return repository.findByProjectIdAndStatusOrderById(projectId, "ACCEPTED").stream()
                .map(application -> new TeamMemberResponse(application.getId(), memberName(application))).toList();
    }

    public ApplicationResponse updateStatus(Long id, String status, Long userId) {
        var projectId = repository.findProjectIdByApplicationId(id).orElse(null);
        if (projectId == null) return null;
        var project = projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        var application = repository.findById(id).orElseThrow(ApplicationNotFoundException::new);
        var previousStatus = application.getStatus();
        if (status.equals(previousStatus)) {
            return toResponse(application, "Статус заявки обновлён");
        }
        switch (previousStatus) {
            case "ACCEPTED" -> throw new ApplicationConflictException("Исключи участника, указав причину");
            case "LEFT", "REMOVED" -> throw new ApplicationConflictException("Участие в проекте завершено");
        }
        if ("ACCEPTED".equals(status)) {
            if (project.isFull()) {
                throw new ApplicationConflictException("В проекте нет свободных мест");
            }
            project.setCurrentMembers(project.getCurrentMembers() + 1);
            var applicant = application.getApplicantUser();
            if (applicant != null) {
                notifications.send(List.of(applicant.getId()), NotificationType.APPLICATION_ACCEPTED,
                        project.getTitle(), project.getOwner().getDisplayName(), null, null);
            }
        }
        application.setStatus(status);
        return toResponse(application, "Статус заявки обновлён");
    }

    public void endMembership(Long id, Long userId, String reason, boolean removed) {
        var projectId = repository.findProjectIdByApplicationId(id).orElseThrow(ApplicationNotFoundException::new);
        var project = projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        var application = repository.findById(id).orElseThrow(ApplicationNotFoundException::new);
        var applicant = application.getApplicantUser();
        var owner = project.getOwner();
        if (removed) {
            requireOwner(project, userId);
        } else if (owner == null || applicant == null || !applicant.getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
        if (!"ACCEPTED".equals(application.getStatus())) {
            throw new ApplicationConflictException("Заявка не относится к действующему участнику");
        }

        var recipients = new LinkedHashSet<Long>();
        recipients.add(owner.getId());
        for (var member : repository.findByProjectIdAndStatusOrderById(projectId, "ACCEPTED")) {
            var memberUser = member.getApplicantUser();
            if (!member.getId().equals(id) && memberUser != null) {
                recipients.add(memberUser.getId());
            }
        }
        if (removed && applicant != null) {
            recipients.add(applicant.getId());
        }
        application.setStatus(removed ? "REMOVED" : "LEFT");
        project.setCurrentMembers(project.getCurrentMembers() - 1);
        var type = removed ? NotificationType.MEMBER_REMOVED : NotificationType.MEMBER_LEFT;
        var name = memberName(application);
        notifications.send(recipients, type, project.getTitle(), removed ? owner.getDisplayName() : name, name, reason);
    }

    private void requireOwner(ProjectEntity project, Long userId) {
        if (project.getOwner() == null || !project.getOwner().getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
    }

    private String memberName(ApplicationEntity application) {
        var user = application.getApplicantUser();
        return user == null ? application.getApplicant() : user.getDisplayName();
    }

    private ApplicationResponse toResponse(ApplicationEntity application, String message) {
        return new ApplicationResponse(application.getId(), application.getProjectId(), application.getApplicant(),
                application.getAbout(), application.getSkills(), application.getStatus(), message,
                application.getContacts(), projectRepository.findById(application.getProjectId())
                        .map(com.teamfinder.project.ProjectEntity::getTitle).orElse("Проект удалён"));
    }
}
