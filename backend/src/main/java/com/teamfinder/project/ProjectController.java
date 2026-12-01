package com.teamfinder.project;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import org.springframework.security.core.Authentication;

@RestController
@RequestMapping("/api")
public class ProjectController {
    private final ProjectStore projectStore;

    public ProjectController(ProjectStore projectStore) {
        this.projectStore = projectStore;
    }

    @GetMapping("/projects")
    public List<ProjectResponse> getProjects() {
        return projectStore.findAll();
    }

    @GetMapping("/users/me/projects")
    public List<ProjectResponse> getMyProjects(Authentication authentication) {
        return projectStore.findByOwner(currentUserId(authentication));
    }

    @PostMapping("/projects")
    @ResponseStatus(HttpStatus.CREATED)
    public ProjectResponse createProject(@Valid @RequestBody ProjectRequest request,
                                         Authentication authentication) {
        return projectStore.create(request, currentUserId(authentication));
    }

    private Long currentUserId(Authentication authentication) {
        return Long.valueOf(authentication.getName());
    }
}
