package com.teamfinder.application;

import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@Transactional
public class ApplicationStore {
    private final ApplicationRepository repository;
    private final UserRepository userRepository;
    private final ProjectRepository projectRepository;

    public ApplicationStore(ApplicationRepository repository, UserRepository userRepository,
                            ProjectRepository projectRepository) {
        this.repository = repository;
        this.userRepository = userRepository;
        this.projectRepository = projectRepository;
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
        return toResponse(repository.save(application), "Заявка отправлена");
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

    public ApplicationResponse updateStatus(Long id, String status, Long userId) {
        var projectId = repository.findProjectIdByApplicationId(id).orElse(null);
        if (projectId == null) return null;
        var project = projectRepository.findLockedById(projectId).orElseThrow(ApplicationNotFoundException::new);
        if (project.getOwner() == null || !project.getOwner().getId().equals(userId)) {
            throw new ApplicationForbiddenException();
        }
        var application = repository.findById(id).orElseThrow(ApplicationNotFoundException::new);
        boolean wasAccepted = "ACCEPTED".equals(application.getStatus());
        boolean accepting = "ACCEPTED".equals(status);
        if (accepting != wasAccepted) {
            var currentMembers = project.getCurrentMembers();
            if (accepting && project.isFull()) {
                throw new ApplicationConflictException("В проекте нет свободных мест");
            }
            project.setCurrentMembers(currentMembers + (accepting ? 1 : -1));
        }
        application.setStatus(status);
        return toResponse(application, "Статус заявки обновлён");
    }

    private ApplicationResponse toResponse(ApplicationEntity application, String message) {
        return new ApplicationResponse(application.getId(), application.getProjectId(), application.getApplicant(),
                application.getAbout(), application.getSkills(), application.getStatus(), message,
                application.getContacts(), projectRepository.findById(application.getProjectId())
                        .map(com.teamfinder.project.ProjectEntity::getTitle).orElse("Проект удалён"));
    }
}
