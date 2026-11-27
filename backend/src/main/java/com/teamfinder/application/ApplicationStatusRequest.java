package com.teamfinder.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record ApplicationStatusRequest(
        @NotBlank
        @Pattern(regexp = "ACCEPTED|REJECTED", message = "status must be ACCEPTED or REJECTED")
        String status
) {
}
