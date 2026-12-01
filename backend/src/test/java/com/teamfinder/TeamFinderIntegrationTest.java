package com.teamfinder;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.teamfinder.application.ApplicationRepository;
import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@Testcontainers
class TeamFinderIntegrationTest {
    @Container
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine");

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private ApplicationRepository applicationRepository;

    @Autowired
    private ProjectRepository projectRepository;

    @Autowired
    private UserRepository userRepository;

    @DynamicPropertySource
    static void databaseProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
        registry.add("security.jwt.secret", () -> "integration-test-secret-that-is-long-enough-123456");
    }

    @BeforeEach
    void clearDatabase() {
        applicationRepository.deleteAll();
        projectRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    void persistsRegistrationLoginAndProfileInPostgres() throws Exception {
        var registration = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"anna@example.com","password":"password123","displayName":"Анна"}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.email").value("anna@example.com"))
                .andReturn();
        var token = tokenFrom(registration);

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"ANNA@example.com","password":"password123","displayName":"Дубликат"}
                                """))
                .andExpect(status().isConflict());

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"ANNA@example.com","password":"password123"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.user.displayName").value("Анна"));

        mockMvc.perform(get("/api/users/me").header("Authorization", bearer(token)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.about").value(""));

        mockMvc.perform(put("/api/users/me")
                        .header("Authorization", bearer(token))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"displayName":"Анна Смирнова","about":"Дизайнер","skills":["Figma","UX research","Figma"]}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Анна Смирнова"))
                .andExpect(jsonPath("$.skills[0]").value("Figma"))
                .andExpect(jsonPath("$.skills.length()").value(2));

        mockMvc.perform(get("/api/users/me").header("Authorization", bearer(token)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.about").value("Дизайнер"))
                .andExpect(jsonPath("$.skills[1]").value("UX research"));
    }

    @Test
    void rejectsMissingAndInvalidAuthentication() throws Exception {
        mockMvc.perform(get("/api/applications"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/applications")
                        .header("Authorization", "Bearer invalid-token"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/projects"))
                .andExpect(status().isOk());
    }

    @Test
    void persistsProjectApplicationAndOwnerOnlyStatusChanges() throws Exception {
        var ownerToken = registerAndGetToken("owner@example.com", "Владелец");
        var applicantToken = registerAndGetToken("applicant@example.com", "Участник");

        var project = mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(ownerToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"title":"Green City","type":"Хакатон","description":"Экологичный сервис","skills":["Flutter","Figma"],"location":"Онлайн","deadline":"30 июня","maxMembers":4}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.title").value("Green City"))
                .andReturn();
        var projectId = idFrom(project);

        mockMvc.perform(get("/api/projects"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.title == 'Green City')]").isNotEmpty());

        var application = mockMvc.perform(post("/api/projects/" + projectId + "/applications")
                        .header("Authorization", bearer(applicantToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"about":"Flutter developer","skills":"Dart, Flutter","contacts":"@applicant"}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andReturn();
        var applicationId = idFrom(application);

        mockMvc.perform(get("/api/users/me/applications")
                        .header("Authorization", bearer(applicantToken)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].projectId").value(projectId))
                .andExpect(jsonPath("$[0].applicant").value("Участник"));

        mockMvc.perform(patch("/api/applications/" + applicationId + "/status")
                        .header("Authorization", bearer(applicantToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"ACCEPTED\"}"))
                .andExpect(status().isForbidden());

        mockMvc.perform(patch("/api/applications/" + applicationId + "/status")
                        .header("Authorization", bearer(ownerToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"ACCEPTED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACCEPTED"));

        mockMvc.perform(patch("/api/applications/" + applicationId + "/status")
                        .header("Authorization", bearer(ownerToken))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"WAITING\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsApplicationToOwnProject() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var projectId = createProject(owner, "Own project");
        mockMvc.perform(post("/api/projects/" + projectId + "/applications")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"@owner\"}"))
                .andExpect(status().isForbidden());
        org.junit.jupiter.api.Assertions.assertEquals(0, applicationRepository.count());
    }

    @Test
    void requiresNonBlankContactsAndExistingProject() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var projectId = createProject(owner, "Project");
        for (var body : java.util.List.of(
                "{\"about\":\"Developer\",\"skills\":\"Dart\"}",
                "{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":null}",
                "{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"   \"}")) {
            mockMvc.perform(post("/api/projects/" + projectId + "/applications")
                            .header("Authorization", bearer(applicant))
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest());
        }
        mockMvc.perform(post("/api/projects/999999/applications")
                        .header("Authorization", bearer(applicant))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"@applicant\"}"))
                .andExpect(status().isNotFound());
        org.junit.jupiter.api.Assertions.assertEquals(0, applicationRepository.count());
    }

    @Test
    void separatesPrivateOutgoingAndOwnerInboxAndTracksDecisions() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var stranger = registerAndGetToken("stranger@example.com", "Stranger");
        var projectId = createProject(owner, "Owner project");
        createProject(stranger, "Other project");
        var created = mockMvc.perform(post("/api/projects/" + projectId + "/applications")
                        .header("Authorization", bearer(applicant))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"  @applicant  \"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.contacts").value("@applicant"))
                .andExpect(jsonPath("$.projectTitle").value("Owner project"))
                .andReturn();
        var applicationId = idFrom(created);
        mockMvc.perform(get("/api/applications").header("Authorization", bearer(owner)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].contacts").value("@applicant"));
        for (var token : java.util.List.of(applicant, stranger)) {
            mockMvc.perform(get("/api/applications").header("Authorization", bearer(token)))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        }
        for (var token : java.util.List.of(owner, stranger)) {
            mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(token)))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        }
        mockMvc.perform(get("/api/users/me/projects").header("Authorization", bearer(owner)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(projectId))
                .andExpect(jsonPath("$[0].ownerId").isNumber());
        mockMvc.perform(get("/api/users/me/projects").header("Authorization", bearer(applicant)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        for (var decision : java.util.List.of("ACCEPTED", "REJECTED")) {
            mockMvc.perform(patch("/api/applications/" + applicationId + "/status")
                            .header("Authorization", bearer(stranger))
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"status\":\"" + decision + "\"}"))
                    .andExpect(status().isForbidden());
            mockMvc.perform(patch("/api/applications/" + applicationId + "/status")
                            .header("Authorization", bearer(owner))
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"status\":\"" + decision + "\"}"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.status").value(decision));
            mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(applicant)))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].status").value(decision));
        }
        mockMvc.perform(get("/api/users/me/projects")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/users/me/applications")).andExpect(status().isUnauthorized());
    }

    private long createProject(String token, String title) throws Exception {
        return idFrom(mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(token))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"" + title + "\",\"type\":\"Pet-project\",\"description\":\"Description\",\"skills\":[\"Dart\"],\"location\":\"Online\",\"maxMembers\":4}"))
                .andExpect(status().isCreated()).andReturn());
    }

    private String registerAndGetToken(String email, String displayName) throws Exception {
        var result = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"%s","password":"password123","displayName":"%s"}
                                """.formatted(email, displayName)))
                .andExpect(status().isCreated())
                .andReturn();
        return tokenFrom(result);
    }

    private String tokenFrom(org.springframework.test.web.servlet.MvcResult result) throws Exception {
        return json(result).get("token").asText();
    }

    private long idFrom(org.springframework.test.web.servlet.MvcResult result) throws Exception {
        return json(result).get("id").asLong();
    }

    private JsonNode json(org.springframework.test.web.servlet.MvcResult result) throws Exception {
        return objectMapper.readTree(result.getResponse().getContentAsString());
    }

    private String bearer(String token) {
        return "Bearer " + token;
    }
}
