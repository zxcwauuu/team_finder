package com.teamfinder.project;

import com.teamfinder.config.JwtAuthenticationFilter;
import com.teamfinder.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.Import;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.mockito.Mockito.when;
import static org.mockito.ArgumentMatchers.any;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(ProjectController.class)
@Import({SecurityConfig.class, JwtAuthenticationFilter.class})
@WithMockUser(username = "1")
class ProjectControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private ProjectStore projectStore;

    @Test
    void returnsDemoProjects() throws Exception {
        when(projectStore.findAll(1L)).thenReturn(List.of(
                new ProjectResponse(1L, "EcoTrack — умный город", "Хакатон", "Мария К.", 2, 4, "Описание", List.of("Flutter"), "Москва", "18 мая", "Открыт", 1L),
                new ProjectResponse(2L, "StudyBuddy", "Pet-проект", "Илья П.", 1, 3, "Описание", List.of("Backend"), "Онлайн", null, "Открыт", 1L)
        ));
        mockMvc.perform(get("/api/projects"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].title").value("EcoTrack — умный город"))
                .andExpect(jsonPath("$[1].title").value("StudyBuddy"));
    }

    @Test
    void createsProject() throws Exception {
        when(projectStore.create(any(ProjectRequest.class), org.mockito.ArgumentMatchers.eq(1L))).thenReturn(
                new ProjectResponse(3L, "New project", "Pet-проект", "Анна С.", 1, 4,
                        "Описание", List.of("Flutter"), "Онлайн", null, "Открыт", 1L));

        mockMvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post("/api/projects")
                        .contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"New project\",\"type\":\"Pet-проект\",\"description\":\"Описание\",\"skills\":[\"Flutter\"],\"location\":\"Онлайн\",\"maxMembers\":4}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.title").value("New project"));
    }
}
