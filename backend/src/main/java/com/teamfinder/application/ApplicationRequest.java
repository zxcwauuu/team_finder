package com.teamfinder.application;

import jakarta.validation.constraints.NotBlank;

public record ApplicationRequest(
        @NotBlank String about,
        @NotBlank String skills,
        @NotBlank @jakarta.validation.constraints.Size(max = 255) String contacts
) {
}
