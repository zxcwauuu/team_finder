package com.teamfinder.auth;

public record AuthResponse(String token, UserResponse user) {
}
