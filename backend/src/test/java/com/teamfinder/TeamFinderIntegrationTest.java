package com.teamfinder;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.teamfinder.application.ApplicationRepository;
import com.teamfinder.project.ProjectEntity;
import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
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

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @DynamicPropertySource
    static void databaseProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
        registry.add("security.jwt.secret", () -> "integration-test-secret-that-is-long-enough-123456");
    }

    @BeforeAll
    static void verifyFreshDatabaseHasNoDemoProjects(@Autowired ProjectRepository projectRepository) {
        org.junit.jupiter.api.Assertions.assertEquals(0, projectRepository.count());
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

    @Test
    void rejectsApplicationsForLegacyProjectsWithoutAnOwner() throws Exception {
        var project = projectRepository.save(new ProjectEntity(
                "Legacy project", "Pet-project", "Demo", 1, 4,
                "Description", java.util.List.of("Dart"), "Online", null, "Open"));
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");

        mockMvc.perform(post("/api/projects/" + project.getId() + "/applications")
                        .header("Authorization", bearer(applicant))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"@applicant\"}"))
                .andExpect(status().isForbidden());
        org.junit.jupiter.api.Assertions.assertEquals(0, applicationRepository.count());
    }

    @Test
    void acceptsOnlyOneApplicationPerApplicantInApiAndDatabase() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var project = createProject(owner, "Team");
        var application = submitApplication(project, applicant).andExpect(status().isCreated()).andReturn();

        submitApplication(project, applicant).andExpect(status().isConflict());
        assertThrows(DataIntegrityViolationException.class, () -> jdbcTemplate.update("""
                insert into applications (project_id, applicant_user_id, applicant, about, skills, status)
                select project_id, applicant_user_id, applicant, about, skills, status from applications where id = ?
                """, idFrom(application)));
        assertEquals(1, applicationRepository.count());
    }

    @Test
    void reservesTheLastPlaceOnlyOnceAndReleasesItOnRejection() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var first = registerAndGetToken("first@example.com", "First");
        var second = registerAndGetToken("second@example.com", "Second");
        var project = createProject(owner, "Team", 2);
        var firstApplication = idFrom(submitApplication(project, first).andExpect(status().isCreated()).andReturn());
        var secondApplication = idFrom(submitApplication(project, second).andExpect(status().isCreated()).andReturn());
        var start = new CyclicBarrier(2);

        int firstStatus;
        int secondStatus;
        try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
            var firstResult = executor.submit(() -> {
                start.await(5, TimeUnit.SECONDS);
                return changeStatus(firstApplication, owner, "ACCEPTED").andReturn().getResponse().getStatus();
            });
            var secondResult = executor.submit(() -> {
                start.await(5, TimeUnit.SECONDS);
                return changeStatus(secondApplication, owner, "ACCEPTED").andReturn().getResponse().getStatus();
            });
            firstStatus = firstResult.get(10, TimeUnit.SECONDS);
            secondStatus = secondResult.get(10, TimeUnit.SECONDS);
        }
        assertEquals(200, Math.min(firstStatus, secondStatus));
        assertEquals(409, Math.max(firstStatus, secondStatus));
        var accepted = firstStatus == 200 ? firstApplication : secondApplication;
        var pending = firstStatus == 200 ? secondApplication : firstApplication;
        assertEquals("PENDING", applicationRepository.findById(pending).orElseThrow().getStatus());
        changeStatus(accepted, owner, "ACCEPTED").andExpect(status().isOk());
        mockMvc.perform(get("/api/projects"))
                .andExpect(jsonPath("$[0].currentMembers").value(2))
                .andExpect(jsonPath("$[0].status").value("Команда набрана"));
        var third = registerAndGetToken("third@example.com", "Third");
        submitApplication(project, third)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value("Команда набрана. Приём заявок закрыт."));
        assertEquals(2, applicationRepository.count());
        changeStatus(accepted, owner, "REJECTED").andExpect(status().isOk());
        changeStatus(accepted, owner, "REJECTED").andExpect(status().isOk());
        mockMvc.perform(get("/api/projects"))
                .andExpect(jsonPath("$[0].currentMembers").value(1))
                .andExpect(jsonPath("$[0].status").value("Открыт"));
        submitApplication(project, third).andExpect(status().isCreated());
        changeStatus(pending, owner, "ACCEPTED").andExpect(status().isOk());
        mockMvc.perform(get("/api/projects")).andExpect(jsonPath("$[0].currentMembers").value(2));
    }

    @Test
    void projectTextLimitsMatchDatabaseAndRepeatedSkillsAreSavedOnce() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var boundary = "😀".repeat(255);
        var request = objectMapper.createObjectNode()
                .put("title", "Project").put("type", "Pet-project").put("description", boundary)
                .put("location", "Online").put("maxMembers", 4);
        request.putArray("skills").add("Dart").add(" Dart ").add("Flutter").add("Dart").add(boundary);

        for (var field : java.util.List.of("title", "type", "description", "location", "deadline")) {
            var invalid = request.deepCopy().put(field, boundary + "a");
            mockMvc.perform(post("/api/projects")
                            .header("Authorization", bearer(owner))
                            .contentType(MediaType.APPLICATION_JSON).content(invalid.toString()))
                    .andExpect(status().isBadRequest());
        }
        var invalidSkill = request.deepCopy();
        invalidSkill.putArray("skills").add(boundary + "a");
        mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content(invalidSkill.toString()))
                .andExpect(status().isBadRequest());

        mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content(request.toString()))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.description").value(boundary))
                .andExpect(jsonPath("$.skills.length()").value(3))
                .andExpect(jsonPath("$.skills[0]").value("Dart"))
                .andExpect(jsonPath("$.skills[1]").value("Flutter"))
                .andExpect(jsonPath("$.skills[2]").value(boundary));
        assertEquals(3, jdbcTemplate.queryForObject("select count(*) from project_skills", Integer.class));
    }

    @Test
    void applicationTextLimitsMatchDatabase() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var project = createProject(owner, "Project");
        var boundary = "😀".repeat(255);
        var request = objectMapper.createObjectNode().put("about", boundary)
                .put("skills", boundary).put("contacts", boundary);

        for (var field : java.util.List.of("about", "skills", "contacts")) {
            var invalid = request.deepCopy().put(field, boundary + "a");
            mockMvc.perform(post("/api/projects/" + project + "/applications")
                            .header("Authorization", bearer(applicant))
                            .contentType(MediaType.APPLICATION_JSON).content(invalid.toString()))
                    .andExpect(status().isBadRequest());
        }
        mockMvc.perform(post("/api/projects/" + project + "/applications")
                        .header("Authorization", bearer(applicant))
                        .contentType(MediaType.APPLICATION_JSON).content(request.toString()))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.about").value(boundary))
                .andExpect(jsonPath("$.skills").value(boundary))
                .andExpect(jsonPath("$.contacts").value(boundary));
        assertEquals(1, applicationRepository.count());
    }

    private ResultActions submitApplication(long project, String applicant) throws Exception {
        return mockMvc.perform(post("/api/projects/" + project + "/applications")
                .header("Authorization", bearer(applicant))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"about\":\"Developer\",\"skills\":\"Dart\",\"contacts\":\"@applicant\"}"));
    }

    private ResultActions changeStatus(long application, String owner, String status) throws Exception {
        return mockMvc.perform(patch("/api/applications/" + application + "/status")
                .header("Authorization", bearer(owner))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"status\":\"" + status + "\"}"));
    }

    private long createProject(String token, String title) throws Exception {
        return createProject(token, title, 4);
    }

    private long createProject(String token, String title, int maxMembers) throws Exception {
        return idFrom(mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(token))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"" + title + "\",\"type\":\"Pet-project\",\"description\":\"Description\",\"skills\":[\"Dart\"],\"location\":\"Online\",\"maxMembers\":" + maxMembers + "}"))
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
