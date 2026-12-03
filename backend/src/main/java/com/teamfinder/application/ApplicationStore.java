package com.teamfinder.application;

import com.teamfinder.notification.NotificationStore;
import com.teamfinder.notification.NotificationType;
import com.teamfinder.project.ProjectEntity;
import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.function.Function;
import java.util.stream.Collectors;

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
        if (project.isClosed()) {
            throw new ApplicationConflictException("Набор в проект закрыт");
        }
        if (project.isFull()) {
            throw new ApplicationConflictException("Команда набрана. Приём заявок закрыт.");
        }
        var user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Недействительная сессия"));
        var application = new ApplicationEntity(projectId, user, request.about(), request.skills(), "PENDING");
        application.setContacts(request.contacts().trim());
        repository.save(application);
        notifications.send(List.of(project.getOwner().getId()), NotificationType.APPLICATION_RECEIVED,
                project.getTitle(), user.getDisplayName(), null, null);
        return toResponse(application, "Заявка отправлена", project);
    }

    @Transactional(readOnly = true)
    public List<ApplicationResponse> findAll() {
        return toResponses(repository.findAll());
    }

    @Transactional(readOnly = true)
    public List<ApplicationResponse> findIncoming(Long userId) {
        return toResponses(repository.findByProjectOwnerId(userId));
    }

    @Transactional(readOnly = true)
    public List<ApplicationResponse> findOutgoing(Long userId) {
        return toResponses(repository.findByApplicantUserId(userId));
    }

    @Transactional(readOnly = true)
    public List<TeamMemberResponse> findMembers(Long projectId, Long userId) {
        var project = projectRepository.findById(projectId).orElseThrow(ApplicationNotFoundException::new);
        var isOwner = project.getOwner() != null && project.getOwner().getId().equals(userId);
        var isAcceptedMember = repository.existsByProjectIdAndApplicantUserIdAndStatus(projectId, userId, "ACCEPTED");
        if (!isOwner && !isAcceptedMember) {
            throw new ApplicationForbiddenException();
        }
        return repository.findByProjectIdAndStatusOrderById(projectId, "ACCEPTED").stream()
                .map(application -> {
                    var isSender = application.getApplicantUser() != null
                            && application.getApplicantUser().getId().equals(userId);
                    var contacts = (isOwner || isSender) ? application.getContacts() : null;
                    return new TeamMemberResponse(application.getId(), memberName(application), contacts);
                })
                .toList();
    }

    public ApplicationResponse updateStatus(Long id, String status, Long userId) {
        var projectId = repository.findProjectIdByApplicationId(id).orElse(null);
        if (projectId == null) return null;
        var project = projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        var application = repository.findById(id).orElseThrow(ApplicationNotFoundException::new);
        var previousStatus = application.getStatus();
        if (status.equals(previousStatus)) {
            return toResponse(application, "Статус заявки обновлён", project);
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
        } else if ("REJECTED".equals(status)) {
            var applicant = application.getApplicantUser();
            if (applicant != null) {
                notifications.send(List.of(applicant.getId()), NotificationType.APPLICATION_REJECTED,
                        project.getTitle(), project.getOwner().getDisplayName(), null, null);
            }
        }
        application.setStatus(status);
        return toResponse(application, "Статус заявки обновлён", project);
    }

    public void withdraw(Long id, Long userId) {
        var projectId = repository.findProjectIdByApplicationId(id).orElseThrow(ApplicationNotFoundException::new);
        projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        var application = repository.findById(id).orElseThrow(ApplicationNotFoundException::new);
        var applicant = application.getApplicantUser();
        if (applicant == null || !applicant.getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
        if (!"PENDING".equals(application.getStatus())) {
            throw new ApplicationConflictException("Можно отозвать только заявку на рассмотрении");
        }
        repository.delete(application);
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
        if (!removed) {
            recipients.add(owner.getId());
        }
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
        project.setCurrentMembers(Math.max(1, project.getCurrentMembers() - 1));
        var type = removed ? NotificationType.MEMBER_REMOVED : NotificationType.MEMBER_LEFT;
        var name = memberName(application);
        var subjectUserId = removed && applicant != null ? applicant.getId() : null;
        notifications.send(recipients, type, project.getTitle(), removed ? owner.getDisplayName() : name,
                name, reason, subjectUserId);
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

    private List<ApplicationResponse> toResponses(List<ApplicationEntity> applications) {
        if (applications.isEmpty()) return List.of();
        var projectIds = applications.stream().map(ApplicationEntity::getProjectId).distinct().toList();
        var projectsById = projectRepository.findAllWithOwnerByIdIn(projectIds).stream()
                .collect(Collectors.toMap(ProjectEntity::getId, Function.identity()));
        return applications.stream()
                .map(application -> toResponse(application, "", projectsById.get(application.getProjectId())))
                .toList();
    }

    private ApplicationResponse toResponse(ApplicationEntity application, String message, ProjectEntity project) {
        var projectTitle = project == null ? "Проект удалён" : project.getTitle();
        var owner = project == null ? null : project.getOwner();
        var ownerName = owner == null ? (project == null ? null : project.getAuthor()) : owner.getDisplayName();
        var ownerContacts = "ACCEPTED".equals(application.getStatus()) && owner != null
                ? owner.getEffectiveContacts()
                : null;
        return new ApplicationResponse(application.getId(), application.getProjectId(), memberName(application),
                application.getAbout(), application.getSkills(), application.getStatus(), message,
                application.getContacts(), projectTitle, ownerName, ownerContacts);
    }
}
