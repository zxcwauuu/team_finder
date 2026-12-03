package com.teamfinder.application;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import org.springframework.security.core.Authentication;

@RestController
@RequestMapping("/api")
public class ApplicationController {
    private final ApplicationStore applicationStore;

    public ApplicationController(ApplicationStore applicationStore) {
        this.applicationStore = applicationStore;
    }

    @GetMapping("/applications")
    public List<ApplicationResponse> getApplications(Authentication authentication) {
        return applicationStore.findIncoming(currentUserId(authentication));
    }

    @GetMapping("/users/me/applications")
    public List<ApplicationResponse> getMyApplications(Authentication authentication) {
        return applicationStore.findOutgoing(currentUserId(authentication));
    }

    @GetMapping("/projects/{projectId}/members")
    public List<TeamMemberResponse> getMembers(@PathVariable Long projectId, Authentication authentication) {
        return applicationStore.findMembers(projectId, currentUserId(authentication));
    }

    @PostMapping("/applications/{applicationId}/remove")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void removeMember(@PathVariable Long applicationId, @Valid @RequestBody MembershipEndRequest request,
                             Authentication authentication) {
        applicationStore.endMembership(applicationId, currentUserId(authentication), request.reason(), true);
    }

    @PostMapping("/applications/{applicationId}/leave")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void leaveTeam(@PathVariable Long applicationId, @Valid @RequestBody MembershipEndRequest request,
                          Authentication authentication) {
        applicationStore.endMembership(applicationId, currentUserId(authentication), request.reason(), false);
    }

    @PostMapping("/projects/{projectId}/applications")
    @ResponseStatus(HttpStatus.CREATED)
    public ApplicationResponse createApplication(
            @PathVariable Long projectId,
            @Valid @RequestBody ApplicationRequest request,
            Authentication authentication
    ) {
        return applicationStore.create(projectId, request, currentUserId(authentication));
    }

    @DeleteMapping("/applications/{applicationId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void withdrawApplication(@PathVariable Long applicationId, Authentication authentication) {
        applicationStore.withdraw(applicationId, currentUserId(authentication));
    }

    @PatchMapping("/applications/{applicationId}/status")
    public ApplicationResponse updateStatus(
            @PathVariable Long applicationId,
            @Valid @RequestBody ApplicationStatusRequest request,
            Authentication authentication
    ) {
        var response = applicationStore.updateStatus(applicationId, request.status(), currentUserId(authentication));
        if (response == null) {
            throw new ApplicationNotFoundException();
        }
        return response;
    }

    private Long currentUserId(Authentication authentication) {
        return Long.valueOf(authentication.getName());
    }
}
