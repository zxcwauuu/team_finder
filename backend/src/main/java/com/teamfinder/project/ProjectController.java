package com.teamfinder.project;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import org.springframework.security.core.Authentication;

@RestController
@RequestMapping("/api/projects")
public class ProjectController {
    private final ProjectStore projectStore;

    public ProjectController(ProjectStore projectStore) {
        this.projectStore = projectStore;
    }

    @GetMapping
    public List<ProjectResponse> getProjects() {
        return projectStore.findAll();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ProjectResponse createProject(@Valid @RequestBody ProjectRequest request,
                                         Authentication authentication) {
        return projectStore.create(request, currentUserId(authentication));
    }

    private Long currentUserId(Authentication authentication) {
        return Long.valueOf(authentication.getName());
    }
}
