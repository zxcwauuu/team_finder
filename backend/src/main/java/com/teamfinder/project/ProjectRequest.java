package com.teamfinder.project;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.hibernate.validator.constraints.CodePointLength;

import java.util.List;

public record ProjectRequest(
        @NotBlank @CodePointLength(max = 255) String title,
        @NotBlank @CodePointLength(max = 255) String type,
        @NotBlank @CodePointLength(max = 255) String description,
        List<@NotNull @CodePointLength(max = 255) String> skills,
        @NotBlank @CodePointLength(max = 255) String location,
        @CodePointLength(max = 255) String deadline,
        @Min(2) int maxMembers
) {
}
