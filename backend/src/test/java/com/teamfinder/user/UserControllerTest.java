package com.teamfinder.user;

import com.teamfinder.config.JwtAuthenticationFilter;
import com.teamfinder.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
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
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(UserController.class)
@Import({SecurityConfig.class, JwtAuthenticationFilter.class})
class UserControllerTest {
    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private UserRepository userRepository;

    @ParameterizedTest
    @CsvSource({"/api/users/me, PUT", "/api/projects, POST", "/api/applications/1/status, PATCH"})
    void allowsBrowserPreflightWithoutAuthentication(String path, String method) throws Exception {
        mockMvc.perform(options(path)
                        .header("Origin", "http://127.0.0.1:8081")
                        .header("Access-Control-Request-Method", method)
                        .header("Access-Control-Request-Headers", "authorization,content-type"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", "http://127.0.0.1:8081"))
                .andExpect(header().string("Access-Control-Allow-Headers", "authorization, content-type"));
    }

    @Test
    void rejectsUnauthenticatedBrowserProfileUpdateWithCorsHeaders() throws Exception {
        mockMvc.perform(put("/api/users/me")
                        .header("Origin", "http://127.0.0.1:8081")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string("Access-Control-Allow-Origin", "http://127.0.0.1:8081"));
    }

    @Test
    void updatesCurrentUserProfile() throws Exception {
        var user = new UserEntity("anna@example.com", "hash", "Анна");
        when(userRepository.findById(1L)).thenReturn(Optional.of(user));
        when(userRepository.save(any(UserEntity.class))).thenAnswer(invocation -> invocation.getArgument(0));

        mockMvc.perform(put("/api/users/me")
                        .with(authentication(new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(
                                "1", null, java.util.List.of())))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Анна Смирнова\",\"about\":\"Дизайнер\",\"skills\":[\"Figma\",\"UX research\"],\"contacts\":\"@anna\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Анна Смирнова"))
                .andExpect(jsonPath("$.about").value("Дизайнер"))
                .andExpect(jsonPath("$.skills[0]").value("Figma"))
                .andExpect(jsonPath("$.contacts").value("@anna"));
    }
}
