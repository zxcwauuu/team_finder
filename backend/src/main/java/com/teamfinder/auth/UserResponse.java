package com.teamfinder.auth;

import java.util.List;

public record UserResponse(Long id, String email, String displayName, String about, List<String> skills, String contacts) {
}
