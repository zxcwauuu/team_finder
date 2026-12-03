package com.teamfinder.user;

import com.teamfinder.auth.UserResponse;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/users/me")
public class UserController {
    private final UserRepository userRepository;

    public UserController(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @GetMapping
    public UserResponse getProfile(Authentication authentication) {
        return toResponse(currentUser(authentication));
    }

    @PutMapping
    public UserResponse updateProfile(Authentication authentication,
                                      @Valid @RequestBody ProfileUpdateRequest request) {
        var user = currentUser(authentication);
        var skills = request.skills().stream()
                .map(String::trim)
                .filter(skill -> !skill.isBlank())
                .distinct()
                .collect(Collectors.joining(","));
        var contacts = request.contacts() == null ? "" : request.contacts().trim();
        user.updateProfile(request.displayName().trim(), request.about().trim(), skills, contacts);
        return toResponse(userRepository.save(user));
    }

    private UserEntity currentUser(Authentication authentication) {
        try {
            return userRepository.findById(Long.parseLong(authentication.getName()))
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Пользователь не найден"));
        } catch (NumberFormatException exception) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Недействительная сессия");
        }
    }

    private UserResponse toResponse(UserEntity user) {
        var skills = user.getSkills().isBlank()
                ? java.util.List.<String>of()
                : java.util.Arrays.stream(user.getSkills().split(","))
                        .map(String::trim)
                        .filter(skill -> !skill.isBlank())
                        .toList();
        return new UserResponse(user.getId(), user.getEmail(), user.getDisplayName(),
                user.getAbout(), skills, user.getContacts());
    }
}
