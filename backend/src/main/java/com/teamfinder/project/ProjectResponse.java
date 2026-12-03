package com.teamfinder.project;

import java.util.List;

public record ProjectResponse(
        Long id,
        String title,
        String type,
        String author,
        int currentMembers,
        int maxMembers,
        String description,
        List<String> skills,
        String location,
        String deadline,
        String status,
        Long ownerId,
        Long myApplicationId,
        String myApplicationStatus
) {
    public ProjectResponse(Long id, String title, String type, String author, int currentMembers, int maxMembers,
                           String description, List<String> skills, String location, String deadline,
                           String status, Long ownerId) {
        this(id, title, type, author, currentMembers, maxMembers, description, skills, location, deadline,
                status, ownerId, null, null);
    }
}
