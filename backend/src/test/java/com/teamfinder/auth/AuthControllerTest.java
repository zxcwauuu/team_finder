package com.teamfinder.auth;

import com.teamfinder.config.JwtAuthenticationFilter;
import com.teamfinder.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = AuthController.class, properties = "logging.level.org.springframework.web.servlet.mvc=DEBUG")
@Import({SecurityConfig.class, JwtAuthenticationFilter.class})
@ExtendWith(OutputCaptureExtension.class)
class AuthControllerTest {
    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private AuthService authService;

    @Test
    void startsRegistrationAndReturnsPending() throws Exception {
        when(authService.register(any(RegisterRequest.class))).thenReturn(
                new RegistrationPendingResponse("anna@example.com", 60, 600));

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\",\"password\":\"password123\",\"displayName\":\"Анна\"}"))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.email").value("anna@example.com"))
                .andExpect(jsonPath("$.resendAfterSeconds").value(60))
                .andExpect(jsonPath("$.expiresInSeconds").value(600));
    }

    @Test
    void rejectsShortPasswordWithoutLoggingIt(CapturedOutput output) throws Exception {
        var password = "tf-pw!";
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\",\"password\":\"%s\",\"displayName\":\"Анна\"}"
                                .formatted(password)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").isNotEmpty());

        assertThat(output.getAll()).doesNotContain(password);
    }

    @Test
    void verifiesRegistration() throws Exception {
        when(authService.verifyRegistration(any(VerifyRegistrationRequest.class))).thenReturn(
                new AuthResponse("jwt-token", new UserResponse(1L, "anna@example.com", "Анна", "", List.of(), "")));

        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\",\"code\":\"123456\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.token").value("jwt-token"))
                .andExpect(jsonPath("$.user.email").value("anna@example.com"));
    }

    @Test
    void rejectsInvalidCodeFormatWithoutLoggingIt(CapturedOutput output) throws Exception {
        var badCode = "12ab";
        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\",\"code\":\"%s\"}".formatted(badCode)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.message").value("Код должен состоять из 6 цифр"));

        assertThat(output.getAll()).doesNotContain(badCode);
    }

    @Test
    void resendsRegistrationCode() throws Exception {
        when(authService.resendRegistrationCode(any(ResendCodeRequest.class))).thenReturn(
                new RegistrationPendingResponse("anna@example.com", 60, 600));

        mockMvc.perform(post("/api/auth/register/resend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\"}"))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.email").value("anna@example.com"))
                .andExpect(jsonPath("$.resendAfterSeconds").value(60));
    }

    @Test
    void logsUserIn() throws Exception {
        when(authService.login(any(LoginRequest.class))).thenReturn(
                new AuthResponse("jwt-token", new UserResponse(1L, "anna@example.com", "Анна", "", List.of(), "")));

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"anna@example.com\",\"password\":\"password123\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.user.displayName").value("Анна"));
    }
}
