package com.teamfinder.project;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record ProjectStatusRequest(
        @NotBlank
        @Pattern(regexp = "OPEN|CLOSED", message = "status must be OPEN or CLOSED")
        String status
) {
}
