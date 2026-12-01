package com.teamfinder.application;

public record ApplicationResponse(
        Long id,
        Long projectId,
        String applicant,
        String about,
        String skills,
        String status,
        String message,
        String contacts,
        String projectTitle
) {
}
