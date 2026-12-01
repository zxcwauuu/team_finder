package com.teamfinder.project;

import com.teamfinder.user.UserRepository;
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

    public ProjectResponse create(ProjectRequest request, Long userId) {
        var user = userRepository.findById(userId).orElseThrow();
        var skills = request.skills() == null ? List.<String>of() : request.skills().stream()
                .map(String::strip)
                .filter(skill -> !skill.isEmpty())
                .distinct()
                .toList();
        var project = new ProjectEntity(request.title(), request.type(), user, request.maxMembers(),
                request.description(), skills, request.location(), request.deadline(), "Открыт");
        return toResponse(repository.save(project));
    }

    private ProjectResponse toResponse(ProjectEntity project) {
        return new ProjectResponse(project.getId(), project.getTitle(), project.getType(), project.getAuthor(),
                project.getCurrentMembers(), project.getMaxMembers(), project.getDescription(), project.getSkills(),
                project.getLocation(), project.getDeadline(), project.isFull() ? "Команда набрана" : project.getStatus(),
                project.getOwner() == null ? null : project.getOwner().getId());
    }
}
