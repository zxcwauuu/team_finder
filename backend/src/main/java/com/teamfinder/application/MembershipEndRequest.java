package com.teamfinder.application;

import jakarta.validation.constraints.NotBlank;
import org.hibernate.validator.constraints.CodePointLength;

import java.util.regex.Pattern;

public record MembershipEndRequest(@NotBlank @CodePointLength(max = 500) String reason) {
    private static final Pattern EDGE_WHITESPACE =
            Pattern.compile("\\A[\\s\\uFEFF]+|[\\s\\uFEFF]+\\z", Pattern.UNICODE_CHARACTER_CLASS);

    public MembershipEndRequest {
        if (reason != null) {
            reason = EDGE_WHITESPACE.matcher(reason).replaceAll("");
        }
    }
}
