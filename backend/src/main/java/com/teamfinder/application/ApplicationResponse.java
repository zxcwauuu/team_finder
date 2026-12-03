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
        String projectTitle,
        String ownerName,
        String ownerContacts
) {
    public ApplicationResponse(Long id, Long projectId, String applicant, String about, String skills,
                               String status, String message, String contacts, String projectTitle) {
        this(id, projectId, applicant, about, skills, status, message, contacts, projectTitle, null, null);
    }
}
