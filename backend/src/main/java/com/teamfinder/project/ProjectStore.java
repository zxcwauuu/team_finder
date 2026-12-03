package com.teamfinder.project;

import com.teamfinder.application.ApplicationConflictException;
import com.teamfinder.application.ApplicationEntity;
import com.teamfinder.application.ApplicationForbiddenException;
import com.teamfinder.application.ApplicationNotFoundException;
import com.teamfinder.application.ApplicationRepository;
import com.teamfinder.notification.NotificationStore;
import com.teamfinder.notification.NotificationType;
import com.teamfinder.user.UserRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@Transactional
public class ProjectStore {
    private final ProjectRepository repository;
    private final UserRepository userRepository;
    private final ApplicationRepository applicationRepository;
    private final NotificationStore notifications;

    public ProjectStore(ProjectRepository repository, UserRepository userRepository,
                        ApplicationRepository applicationRepository, NotificationStore notifications) {
        this.repository = repository;
        this.userRepository = userRepository;
        this.applicationRepository = applicationRepository;
        this.notifications = notifications;
    }

    @Transactional(readOnly = true)
    public List<ProjectResponse> findAll(Long currentUserId) {
        Map<Long, ApplicationEntity> myApplications = currentUserId == null
                ? Map.of()
                : applicationRepository.findByApplicantUserId(currentUserId).stream()
                        .collect(Collectors.toMap(ApplicationEntity::getProjectId, Function.identity(), (a, b) -> b));
        return repository.findAllWithDetails().stream()
                .map(project -> toResponse(project, myApplications.get(project.getId())))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ProjectResponse> findByOwner(Long userId) {
        return repository.findByOwnerIdWithDetails(userId).stream()
                .map(project -> toResponse(project, null))
                .toList();
    }

    @Transactional(readOnly = true)
    public ProjectResponse findById(Long projectId, Long currentUserId) {
        var project = repository.findByIdWithDetails(projectId)
                .orElseThrow(ApplicationNotFoundException::new);
        ApplicationEntity myApplication = currentUserId == null
                ? null
                : applicationRepository.findByApplicantUserId(currentUserId).stream()
                        .filter(app -> app.getProjectId().equals(projectId))
                        .findFirst()
                        .orElse(null);
        return toResponse(project, myApplication);
    }

    public ProjectResponse create(ProjectRequest request, Long userId) {
        var user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Недействительная сессия"));
        var skills = normalizeSkills(request.skills());
        var deadline = normalizeDeadline(request.deadline());
        var project = new ProjectEntity(request.title().trim(), request.type().trim(), user, request.maxMembers(),
                request.description().trim(), skills, request.location().trim(), deadline, "Открыт");
        return toResponse(repository.save(project), null);
    }

    public ProjectResponse update(Long projectId, ProjectRequest request, Long userId) {
        var project = repository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        if (request.maxMembers() < project.getCurrentMembers()) {
            throw new ApplicationConflictException(
                    "Нельзя уменьшить размер команды ниже текущего числа участников (" + project.getCurrentMembers() + ")");
        }
        project.updateDetails(
                request.title().trim(),
                request.type().trim(),
                request.maxMembers(),
                request.description().trim(),
                normalizeSkills(request.skills()),
                request.location().trim(),
                normalizeDeadline(request.deadline())
        );
        return toResponse(repository.save(project), null);
    }

    public ProjectResponse updateStatus(Long projectId, String status, Long userId) {
        var project = repository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        project.setStatus("CLOSED".equals(status) ? "Закрыт" : "Открыт");
        return toResponse(repository.save(project), null);
    }

    public void delete(Long projectId, Long userId) {
        var project = repository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        requireOwner(project, userId);
        var owner = project.getOwner();
        var recipients = new LinkedHashSet<Long>();
        for (var member : applicationRepository.findByProjectIdAndStatusOrderById(projectId, "ACCEPTED")) {
            var memberUser = member.getApplicantUser();
            if (memberUser != null && !memberUser.getId().equals(owner.getId())) {
                recipients.add(memberUser.getId());
            }
        }
        if (!recipients.isEmpty()) {
            notifications.send(recipients, NotificationType.PROJECT_DELETED,
                    project.getTitle(), owner.getDisplayName(), null, null);
        }
        applicationRepository.deleteByProjectId(projectId);
        applicationRepository.flush();
        repository.delete(project);
    }

    private void requireOwner(ProjectEntity project, Long userId) {
        if (project.getOwner() == null || !project.getOwner().getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
    }

    private List<String> normalizeSkills(List<String> rawSkills) {
        return rawSkills == null ? List.of() : rawSkills.stream()
                .map(String::strip)
                .filter(skill -> !skill.isEmpty())
                .distinct()
                .toList();
    }

    private String normalizeDeadline(String deadline) {
        if (deadline == null) return null;
        var trimmed = deadline.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private ProjectResponse toResponse(ProjectEntity project, ApplicationEntity myApplication) {
        var status = project.isClosed()
                ? "Закрыт"
                : project.isFull() ? "Команда набрана" : "Открыт";
        var author = project.getOwner() != null ? project.getOwner().getDisplayName() : project.getAuthor();
        return new ProjectResponse(project.getId(), project.getTitle(), project.getType(), author,
                project.getCurrentMembers(), project.getMaxMembers(), project.getDescription(), project.getSkills(),
                project.getLocation(), project.getDeadline(), status,
                project.getOwner() == null ? null : project.getOwner().getId(),
                myApplication == null ? null : myApplication.getId(),
                myApplication == null ? null : myApplication.getStatus());
    }
}
