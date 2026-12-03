package com.teamfinder.project;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import org.hibernate.validator.constraints.CodePointLength;

import java.util.List;

public record ProjectRequest(
        @NotBlank @CodePointLength(max = 80) String title,
        @NotBlank
        @Pattern(
                regexp = "Хакатон|Pet-проект|Учебный проект|Коммерческий проект",
                message = "Недопустимый тип проекта"
        )
        String type,
        @NotBlank @CodePointLength(max = 2000) String description,
        List<@NotNull @CodePointLength(max = 50) String> skills,
        @NotBlank @CodePointLength(max = 100) String location,
        @CodePointLength(max = 255) String deadline,
        @Min(2) int maxMembers
) {
}
