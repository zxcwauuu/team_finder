package com.teamfinder.user;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

public record ProfileUpdateRequest(
        @NotBlank @Size(max = 255) String displayName,
        @NotNull @Size(max = 2000) String about,
        @NotNull @Size(max = 20) List<@NotBlank @Size(max = 50) String> skills,
        @Size(max = 255) String contacts) {
}
