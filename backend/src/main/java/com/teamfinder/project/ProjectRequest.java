package com.teamfinder.project;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;

import java.util.List;

public record ProjectRequest(
        @NotBlank String title,
        @NotBlank String type,
        @NotBlank String description,
        List<String> skills,
        @NotBlank String location,
        String deadline,
        @Min(2) int maxMembers
) {
}
