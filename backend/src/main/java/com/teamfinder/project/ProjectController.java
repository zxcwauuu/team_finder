package com.teamfinder.project;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api")
public class ProjectController {
    private final ProjectStore projectStore;

    public ProjectController(ProjectStore projectStore) {
        this.projectStore = projectStore;
    }

    @GetMapping("/projects")
    public List<ProjectResponse> getProjects(Authentication authentication) {
        return projectStore.findAll(optionalUserId(authentication));
    }

    @GetMapping("/projects/{projectId}")
    public ProjectResponse getProject(@PathVariable Long projectId, Authentication authentication) {
        return projectStore.findById(projectId, optionalUserId(authentication));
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

    @PutMapping("/projects/{projectId}")
    public ProjectResponse updateProject(@PathVariable Long projectId,
                                         @Valid @RequestBody ProjectRequest request,
                                         Authentication authentication) {
        return projectStore.update(projectId, request, currentUserId(authentication));
    }

    @PatchMapping("/projects/{projectId}/status")
    public ProjectResponse updateProjectStatus(@PathVariable Long projectId,
                                               @Valid @RequestBody ProjectStatusRequest request,
                                               Authentication authentication) {
        return projectStore.updateStatus(projectId, request.status(), currentUserId(authentication));
    }

    @DeleteMapping("/projects/{projectId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteProject(@PathVariable Long projectId, Authentication authentication) {
        projectStore.delete(projectId, currentUserId(authentication));
    }

    private Long currentUserId(Authentication authentication) {
        return Long.valueOf(authentication.getName());
    }

    private Long optionalUserId(Authentication authentication) {
        if (authentication == null || !authentication.isAuthenticated()) return null;
        try {
            return Long.valueOf(authentication.getName());
        } catch (NumberFormatException ignored) {
            return null;
        }
    }
}
