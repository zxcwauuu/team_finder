package com.teamfinder.application;

import jakarta.validation.constraints.NotBlank;

public record ApplicationRequest(
        @NotBlank String about,
        @NotBlank String skills
) {
}
