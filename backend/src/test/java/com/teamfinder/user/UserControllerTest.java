package com.teamfinder.user;

import com.teamfinder.config.JwtAuthenticationFilter;
import com.teamfinder.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.authentication;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(UserController.class)
@Import({SecurityConfig.class, JwtAuthenticationFilter.class})
class UserControllerTest {
    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private UserRepository userRepository;

    @Test
    void updatesCurrentUserProfile() throws Exception {
        var user = new UserEntity("anna@example.com", "hash", "Анна");
        when(userRepository.findById(1L)).thenReturn(Optional.of(user));
        when(userRepository.save(any(UserEntity.class))).thenAnswer(invocation -> invocation.getArgument(0));

        mockMvc.perform(put("/api/users/me")
                        .with(authentication(new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(
                                "1", null, java.util.List.of())))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Анна Смирнова\",\"about\":\"Дизайнер\",\"skills\":[\"Figma\",\"UX research\"]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Анна Смирнова"))
                .andExpect(jsonPath("$.about").value("Дизайнер"))
                .andExpect(jsonPath("$.skills[0]").value("Figma"));
    }
}
