package com.teamfinder.application;

import jakarta.validation.constraints.NotBlank;
import org.hibernate.validator.constraints.CodePointLength;

public record ApplicationRequest(
        @NotBlank @CodePointLength(max = 255) String about,
        @NotBlank @CodePointLength(max = 255) String skills,
        @NotBlank @CodePointLength(max = 255) String contacts
) {
}
