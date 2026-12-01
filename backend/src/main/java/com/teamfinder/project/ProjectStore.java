package com.teamfinder.project;

import com.teamfinder.user.UserRepository;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@Transactional
public class ProjectStore {
    private final ProjectRepository repository;
    private final UserRepository userRepository;

    public ProjectStore(ProjectRepository repository, UserRepository userRepository) {
        this.repository = repository;
        this.userRepository = userRepository;
    }

    public List<ProjectResponse> findAll() {
        return repository.findAll().stream().map(this::toResponse).toList();
    }

    public List<ProjectResponse> findByOwner(Long userId) {
        return repository.findByOwnerId(userId).stream().map(this::toResponse).toList();
    }

    public ProjectResponse create(ProjectRequest request) {
        var project = new ProjectEntity(
                request.title(), request.type(), "Анна С.", 1, request.maxMembers(),
                request.description(), request.skills() == null ? List.of() : request.skills(),
                request.location(), request.deadline(), "Открыт");
        return toResponse(repository.save(project));
    }

    public ProjectResponse create(ProjectRequest request, Long userId) {
        var user = userRepository.findById(userId).orElseThrow();
        var project = new ProjectEntity(request.title(), request.type(), user, request.maxMembers(),
                request.description(), request.skills() == null ? List.of() : request.skills(),
                request.location(), request.deadline(), "Открыт");
        return toResponse(repository.save(project));
    }

    @EventListener(ApplicationReadyEvent.class)
    public void seedDemoProjects() {
        if (repository.count() > 0) return;
        repository.saveAll(List.of(
                new ProjectEntity("EcoTrack — умный город", "Хакатон · 3 дня", "Мария К.", 2, 4,
                        "Создаём сервис для отслеживания экологичных привычек жителей города.",
                        List.of("Flutter", "UI/UX", "Python"), "Москва", "18 мая", "Открыт"),
                new ProjectEntity("StudyBuddy", "Pet-проект", "Илья П.", 1, 3,
                        "Приложение, которое помогает находить партнёров для совместной учёбы.",
                        List.of("Backend", "Дизайн"), "Онлайн", null, "Открыт")
        ));
    }

    private ProjectResponse toResponse(ProjectEntity project) {
        return new ProjectResponse(project.getId(), project.getTitle(), project.getType(), project.getAuthor(),
                project.getCurrentMembers(), project.getMaxMembers(), project.getDescription(), project.getSkills(),
                project.getLocation(), project.getDeadline(), project.getStatus(),
                project.getOwner() == null ? null : project.getOwner().getId());
    }
}
