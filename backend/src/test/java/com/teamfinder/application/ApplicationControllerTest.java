package com.teamfinder.application;

import com.teamfinder.config.JwtAuthenticationFilter;
import com.teamfinder.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.anonymous;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(ApplicationController.class)
@Import({SecurityConfig.class, JwtAuthenticationFilter.class})
@WithMockUser(username = "1")
@ExtendWith(OutputCaptureExtension.class)
class ApplicationControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private ApplicationStore applicationStore;

    @Test
    void createsApplication() throws Exception {
        var response = new ApplicationResponse(1L, 1L, "Анна Смирнова", "Flutter developer", "Dart", "PENDING", "Заявка отправлена", "@anna", "Project");
        org.mockito.Mockito.when(applicationStore.create(org.mockito.ArgumentMatchers.eq(1L), org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.eq(1L)))
                .thenReturn(response);
        mockMvc.perform(post("/api/projects/1/applications")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Flutter developer\",\"skills\":\"Dart\",\"contacts\":\"@anna\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING"));
    }

    @Test
    void rejectsEmptyApplication() throws Exception {
        mockMvc.perform(post("/api/projects/1/applications")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"\",\"skills\":\"\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsLongContactsWithoutLoggingThem(CapturedOutput output) throws Exception {
        var contactMarker = "private-contact@example.com";
        var contacts = contactMarker + "x".repeat(255);
        mockMvc.perform(post("/api/projects/1/applications")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Flutter developer\",\"skills\":\"Dart\",\"contacts\":\"%s\"}"
                                .formatted(contacts)))
                .andExpect(status().isBadRequest());

        assertThat(output.getAll()).doesNotContain(contactMarker);
    }

    @Test
    void rejectsUnknownApplicationStatus() throws Exception {
        mockMvc.perform(patch("/api/applications/1/status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"WAITING\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void returnsApplications() throws Exception {
        org.mockito.Mockito.when(applicationStore.findIncoming(1L)).thenReturn(java.util.List.of(
                new ApplicationResponse(1L, 1L, "Анна Смирнова", "Flutter developer", "Dart", "PENDING", "Заявка отправлена", "@anna", "Project")
        ));

        mockMvc.perform(get("/api/applications"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].status").value("PENDING"));
    }

    @Test
    void updatesApplicationStatus() throws Exception {
        org.mockito.Mockito.when(applicationStore.updateStatus(1L, "ACCEPTED", 1L)).thenReturn(
                new ApplicationResponse(1L, 1L, "Анна Смирнова", "Flutter developer", "Dart", "ACCEPTED", "Статус заявки обновлён", "@anna", "Project"));

        mockMvc.perform(patch("/api/applications/1/status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"ACCEPTED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACCEPTED"));
    }

    @Test
    void rejectsUnauthenticatedApplicationRequest() throws Exception {
        mockMvc.perform(get("/api/applications").with(anonymous()))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsStatusUpdateWhenUserIsNotProjectOwner() throws Exception {
        org.mockito.Mockito.when(applicationStore.updateStatus(1L, "ACCEPTED", 1L))
                .thenThrow(new ApplicationForbiddenException());

        mockMvc.perform(patch("/api/applications/1/status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"ACCEPTED\"}"))
                .andExpect(status().isForbidden());
    }
}
