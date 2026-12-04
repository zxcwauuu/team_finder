package com.teamfinder;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.teamfinder.application.ApplicationRepository;
import com.teamfinder.auth.DailyEmailQuota;
import com.teamfinder.auth.PendingRegistrationRepository;
import com.teamfinder.auth.VerificationEmailSender;
import com.teamfinder.config.AuthRateLimiter;
import com.teamfinder.project.ProjectEntity;
import com.teamfinder.project.ProjectRepository;
import com.teamfinder.user.UserRepository;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.MailSendException;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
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

    @Autowired
    private AuthRateLimiter authRateLimiter;

    @Autowired
    private PendingRegistrationRepository pendingRegistrationRepository;

    @Autowired
    private DailyEmailQuota dailyEmailQuota;

    @Autowired
    private CapturingVerificationEmailSender emailSender;

    @TestConfiguration
    static class TestMailConfig {
        @Bean
        @Primary
        CapturingVerificationEmailSender capturingVerificationEmailSender() {
            return new CapturingVerificationEmailSender();
        }
    }

    static final class CapturingVerificationEmailSender implements VerificationEmailSender {
        private final Map<String, String> lastCodes = new ConcurrentHashMap<>();
        private final AtomicBoolean failNext = new AtomicBoolean(false);

        @Override
        public void sendVerificationCode(String email, String code, long ttlMinutes) {
            if (failNext.compareAndSet(true, false)) {
                throw new MailSendException("Simulated SMTP outage");
            }
            lastCodes.put(email.toLowerCase(Locale.ROOT), code);
        }

        String lastCodeFor(String email) {
            var code = lastCodes.get(email.toLowerCase(Locale.ROOT));
            if (code == null) {
                throw new IllegalStateException("No verification code sent for " + email);
            }
            return code;
        }

        void failNextSend() {
            failNext.set(true);
        }

        void reset() {
            lastCodes.clear();
            failNext.set(false);
        }
    }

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
        authRateLimiter.reset();
        dailyEmailQuota.reset();
        emailSender.reset();
        applicationRepository.deleteAll();
        projectRepository.deleteAll();
        pendingRegistrationRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    void persistsRegistrationLoginAndProfileInPostgres() throws Exception {
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"anna@example.com","password":"password123","displayName":"Анна"}
                                """))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.email").value("anna@example.com"))
                .andExpect(jsonPath("$.resendAfterSeconds").value(60));
        assertEquals(0, userRepository.count());

        var code = emailSender.lastCodeFor("anna@example.com");
        var registration = mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"anna@example.com","code":"%s"}
                                """.formatted(code)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.email").value("anna@example.com"))
                .andReturn();
        var token = tokenFrom(registration);
        assertEquals(0, pendingRegistrationRepository.count());

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"ANNA@example.com","password":"password123","displayName":"Дубликат"}
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value("Email уже зарегистрирован"));

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"ANNA@example.com","password":"wrong-password"}
                                """))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.message").value("Неверный email или пароль"));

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
        for (var decision : java.util.List.of("REJECTED", "ACCEPTED")) {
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
    void reservesTheLastPlaceOnlyOnceAndReleasesItOnRemoval() throws Exception {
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
        mockMvc.perform(get("/api/projects/" + project))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentMembers").value(2))
                .andExpect(jsonPath("$.status").value("Команда набрана"));
        mockMvc.perform(get("/api/projects/999999"))
                .andExpect(status().isNotFound());
        var third = registerAndGetToken("third@example.com", "Third");
        submitApplication(project, third)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value("Команда набрана. Приём заявок закрыт."));
        assertEquals(2, applicationRepository.count());
        changeStatus(accepted, owner, "REJECTED").andExpect(status().isConflict());
        var removalStart = new CyclicBarrier(2);
        try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
            var remove = executor.submit(() -> {
                removalStart.await(5, TimeUnit.SECONDS);
                return endMembership(accepted, owner, "remove", "Owner reason").andReturn().getResponse().getStatus();
            });
            var leave = executor.submit(() -> {
                removalStart.await(5, TimeUnit.SECONDS);
                return endMembership(accepted, firstStatus == 200 ? first : second, "leave", "Member reason")
                        .andReturn().getResponse().getStatus();
            });
            var removalStatus = remove.get(10, TimeUnit.SECONDS);
            var leaveStatus = leave.get(10, TimeUnit.SECONDS);
            assertEquals(204, Math.min(removalStatus, leaveStatus));
            assertEquals(409, Math.max(removalStatus, leaveStatus));
        }
        mockMvc.perform(get("/api/projects"))
                .andExpect(jsonPath("$[0].currentMembers").value(1))
                .andExpect(jsonPath("$[0].status").value("Открыт"));
        mockMvc.perform(get("/api/projects/" + project))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentMembers").value(1))
                .andExpect(jsonPath("$.status").value("Открыт"));
        submitApplication(project, third).andExpect(status().isCreated());
        changeStatus(pending, owner, "ACCEPTED").andExpect(status().isOk());
        mockMvc.perform(get("/api/projects")).andExpect(jsonPath("$[0].currentMembers").value(2));
    }

    @Test
    void managesMembershipAndDeliversPrivateNotificationsToTheTeam() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var first = registerAndGetToken("first@example.com", "First");
        var second = registerAndGetToken("second@example.com", "Second");
        var third = registerAndGetToken("third@example.com", "Third");
        var outsider = registerAndGetToken("outsider@example.com", "Outsider");
        var project = createProject(owner, "Team");
        var firstApplication = idFrom(submitApplication(project, first).andExpect(status().isCreated()).andReturn());
        var secondApplication = idFrom(submitApplication(project, second).andExpect(status().isCreated()).andReturn());
        var thirdApplication = idFrom(submitApplication(project, third).andExpect(status().isCreated()).andReturn());
        for (var application : new long[]{firstApplication, secondApplication, thirdApplication}) {
            changeStatus(application, owner, "ACCEPTED").andExpect(status().isOk());
        }
        changeStatus(firstApplication, owner, "ACCEPTED").andExpect(status().isOk());
        notifications(first).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].type").value("APPLICATION_ACCEPTED"));
        notifications(owner).andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].type").value("APPLICATION_RECEIVED"))
                .andExpect(jsonPath("$[0].actorName").value("Third"));

        var members = "/api/projects/" + project + "/members";
        mockMvc.perform(get(members))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get(members).header("Authorization", bearer(outsider)))
                .andExpect(status().isForbidden());
        mockMvc.perform(get(members).header("Authorization", bearer(first)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].contacts").value("@applicant"))
                .andExpect(jsonPath("$[1].contacts").doesNotExist())
                .andExpect(jsonPath("$[2].contacts").doesNotExist());
        mockMvc.perform(get(members).header("Authorization", bearer(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[0].applicationId").value(firstApplication))
                .andExpect(jsonPath("$[0].displayName").value("First"))
                .andExpect(jsonPath("$[0].contacts").value("@applicant"))
                .andExpect(jsonPath("$[1].contacts").value("@applicant"))
                .andExpect(jsonPath("$[2].contacts").value("@applicant"));
        endMembership(firstApplication, outsider, "leave", "Reason").andExpect(status().isForbidden());
        endMembership(firstApplication, second, "remove", "Reason").andExpect(status().isForbidden());
        endMembership(firstApplication, owner, "remove", "  \t ").andExpect(status().isBadRequest());
        endMembership(firstApplication, owner, "remove", "\u00a0\u202f").andExpect(status().isBadRequest());
        endMembership(firstApplication, owner, "remove", null).andExpect(status().isBadRequest());
        endMembership(firstApplication, first, "leave", "x".repeat(501)).andExpect(status().isBadRequest());
        endMembership(firstApplication, owner, "remove", "  Changed roles  ").andExpect(status().isNoContent());
        notifications(first).andExpect(jsonPath("$[0].type").value("MEMBER_REMOVED"))
                .andExpect(jsonPath("$[0].projectTitle").value("Team"))
                .andExpect(jsonPath("$[0].createdAt").isString())
                .andExpect(jsonPath("$[0].reason").value("Changed roles"))
                .andExpect(jsonPath("$[0].forSelf").value(true));
        notifications(owner).andExpect(jsonPath("$.length()").value(3));
        for (var recipient : new String[]{second, third}) {
            notifications(recipient).andExpect(jsonPath("$[0].type").value("MEMBER_REMOVED"))
                    .andExpect(jsonPath("$[0].memberName").value("First"))
                    .andExpect(jsonPath("$[0].reason").value("Changed roles"))
                    .andExpect(jsonPath("$[0].forSelf").value(false));
        }
        endMembership(secondApplication, second, "leave", "Schedule changed").andExpect(status().isNoContent());
        for (var recipient : new String[]{owner, third}) {
            notifications(recipient).andExpect(jsonPath("$[0].type").value("MEMBER_LEFT"))
                    .andExpect(jsonPath("$[0].memberName").value("Second"))
                    .andExpect(jsonPath("$[0].reason").value("Schedule changed"));
        }
        notifications(first).andExpect(jsonPath("$.length()").value(2));
        notifications(second).andExpect(jsonPath("$.length()").value(2));
        notifications(outsider).andExpect(jsonPath("$.length()").value(0));
        mockMvc.perform(get("/api/users/me/notifications")).andExpect(status().isUnauthorized());
        mockMvc.perform(get(members).header("Authorization", bearer(owner)))
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].displayName").value("Third"));
        assertEquals("REMOVED", applicationRepository.findById(firstApplication).orElseThrow().getStatus());
        assertEquals("LEFT", applicationRepository.findById(secondApplication).orElseThrow().getStatus());
        submitApplication(project, first).andExpect(status().isConflict());
        submitApplication(project, second).andExpect(status().isConflict());
        changeStatus(secondApplication, owner, "ACCEPTED").andExpect(status().isConflict());
        mockMvc.perform(get("/api/projects")).andExpect(jsonPath("$[0].currentMembers").value(2));
    }

    @Test
    void projectTextLimitsMatchDatabaseAndRepeatedSkillsAreSavedOnce() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var boundary = "😀".repeat(2000);
        var request = objectMapper.createObjectNode()
                .put("title", "Project").put("type", "Pet-проект").put("description", boundary)
                .put("location", "Online").put("maxMembers", 4);
        var skillBoundary = "😀".repeat(50);
        request.putArray("skills").add("Dart").add(" Dart ").add("Flutter").add("Dart").add(skillBoundary);

        for (var field : java.util.Map.of("title", 80, "description", 2000,
                "location", 100, "deadline", 255).entrySet()) {
            var invalid = request.deepCopy().put(field.getKey(), "😀".repeat(field.getValue() + 1));
            mockMvc.perform(post("/api/projects")
                            .header("Authorization", bearer(owner))
                            .contentType(MediaType.APPLICATION_JSON).content(invalid.toString()))
                    .andExpect(status().isBadRequest());
        }
        var invalidType = request.deepCopy().put("type", "Неизвестный тип");
        mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content(invalidType.toString()))
                .andExpect(status().isBadRequest());
        var invalidSkill = request.deepCopy();
        invalidSkill.putArray("skills").add(skillBoundary + "a");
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
                .andExpect(jsonPath("$.skills[2]").value(skillBoundary));
        assertEquals(3, jdbcTemplate.queryForObject("select count(*) from project_skills", Integer.class));
    }

    @Test
    void editsClosesAndDeletesProjectAndHandlesWithdrawRejectAndUnreadNotifications() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var member = registerAndGetToken("member@example.com", "Member");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var project = createProject(owner, "Initial", 3);

        // Edit project: forbidden for non-owner, allowed for owner
        var updateBody = """
                {"title":"Updated","type":"Учебный проект","description":"Расширенное описание","skills":["Java","Flutter"],"location":"Казань","deadline":"20 июня","maxMembers":4}
                """;
        mockMvc.perform(put("/api/projects/" + project)
                        .header("Authorization", bearer(member))
                        .contentType(MediaType.APPLICATION_JSON).content(updateBody))
                .andExpect(status().isForbidden());
        mockMvc.perform(put("/api/projects/" + project)
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content(updateBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Updated"))
                .andExpect(jsonPath("$.type").value("Учебный проект"))
                .andExpect(jsonPath("$.deadline").value("20 июня"));

        // Member applies -> feed shows myApplicationStatus, can withdraw and re-apply
        var firstApp = idFrom(submitApplication(project, member).andExpect(status().isCreated()).andReturn());
        mockMvc.perform(get("/api/projects").header("Authorization", bearer(member)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].myApplicationId").value(firstApp))
                .andExpect(jsonPath("$[0].myApplicationStatus").value("PENDING"));
        mockMvc.perform(delete("/api/applications/" + firstApp).header("Authorization", bearer(applicant)))
                .andExpect(status().isForbidden());
        mockMvc.perform(delete("/api/applications/" + firstApp).header("Authorization", bearer(member)))
                .andExpect(status().isNoContent());

        // Re-apply and accept -> owner contacts exposed (fallback to email, then profile contacts)
        var memberApp = idFrom(submitApplication(project, member).andExpect(status().isCreated()).andReturn());
        mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(member)))
                .andExpect(jsonPath("$[0].ownerContacts").doesNotExist());
        changeStatus(memberApp, owner, "ACCEPTED").andExpect(status().isOk());
        mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(member)))
                .andExpect(jsonPath("$[0].ownerContacts").value("owner@example.com"));
        mockMvc.perform(put("/api/users/me").header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Owner\",\"about\":\"\",\"skills\":[],\"contacts\":\"@owner_tg\"}"))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(member)))
                .andExpect(jsonPath("$[0].ownerContacts").value("@owner_tg"));

        // Cannot withdraw ACCEPTED application
        mockMvc.perform(delete("/api/applications/" + memberApp).header("Authorization", bearer(member)))
                .andExpect(status().isConflict());

        // Second applicant rejected -> gets APPLICATION_REJECTED notification + unread count/read flow
        var rejectedApp = idFrom(submitApplication(project, applicant).andExpect(status().isCreated()).andReturn());
        changeStatus(rejectedApp, owner, "REJECTED").andExpect(status().isOk());
        notifications(applicant)
                .andExpect(jsonPath("$[0].type").value("APPLICATION_REJECTED"))
                .andExpect(jsonPath("$[0].read").value(false));
        mockMvc.perform(get("/api/users/me/notifications/unread-count").header("Authorization", bearer(applicant)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.count").value(1));
        mockMvc.perform(post("/api/users/me/notifications/read").header("Authorization", bearer(applicant)))
                .andExpect(status().isNoContent());
        mockMvc.perform(get("/api/users/me/notifications/unread-count").header("Authorization", bearer(applicant)))
                .andExpect(jsonPath("$.count").value(0));

        // Close project -> blocks new applications; reopen works
        mockMvc.perform(patch("/api/projects/" + project + "/status")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"CLOSED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("Закрыт"));
        var stranger = registerAndGetToken("stranger@example.com", "Stranger");
        submitApplication(project, stranger).andExpect(status().isConflict());
        mockMvc.perform(patch("/api/projects/" + project + "/status")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"OPEN\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("Открыт"));

        // Delete project -> forbidden for member, succeeds for owner, notifies accepted member
        mockMvc.perform(delete("/api/projects/" + project).header("Authorization", bearer(member)))
                .andExpect(status().isForbidden());
        mockMvc.perform(delete("/api/projects/" + project).header("Authorization", bearer(owner)))
                .andExpect(status().isNoContent());
        assertEquals(0, projectRepository.count());
        assertEquals(0, applicationRepository.count());
        notifications(member).andExpect(jsonPath("$[0].type").value("PROJECT_DELETED"));
    }

    @Test
    void reflectsUpdatedDisplayNameAndKeepsNewestFirstOrderAfterUpdates() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Старый Владелец");
        var applicant = registerAndGetToken("applicant@example.com", "Старый Участник");
        var firstProject = createProject(owner, "First Project", 4);
        var secondProject = createProject(owner, "Second Project", 4);
        var appId = idFrom(submitApplication(firstProject, applicant).andExpect(status().isCreated()).andReturn());

        // Update display names after project and application creation
        mockMvc.perform(put("/api/users/me")
                        .header("Authorization", bearer(owner))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Новый Владелец\",\"about\":\"\",\"skills\":[],\"contacts\":\"\"}"))
                .andExpect(status().isOk());
        mockMvc.perform(put("/api/users/me")
                        .header("Authorization", bearer(applicant))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Новый Участник\",\"about\":\"\",\"skills\":[],\"contacts\":\"\"}"))
                .andExpect(status().isOk());

        // Accept application on firstProject (which updates the row in PostgreSQL)
        changeStatus(appId, owner, "ACCEPTED").andExpect(status().isOk());

        // Order stays newest-first (Second Project before First Project) and author name is updated
        mockMvc.perform(get("/api/projects"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].id").value(secondProject))
                .andExpect(jsonPath("$[0].author").value("Новый Владелец"))
                .andExpect(jsonPath("$[1].id").value(firstProject))
                .andExpect(jsonPath("$[1].author").value("Новый Владелец"));

        // Both incoming and outgoing application lists show the updated applicant displayName
        mockMvc.perform(get("/api/applications").header("Authorization", bearer(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].applicant").value("Новый Участник"));
        mockMvc.perform(get("/api/users/me/applications").header("Authorization", bearer(applicant)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].applicant").value("Новый Участник"))
                .andExpect(jsonPath("$[0].ownerName").value("Новый Владелец"));
    }

    @Test
    void enforcesCorsDefaultDenyBoundaryValidationAndRateLimit() throws Exception {
        // Foreign origin is rejected without Access-Control-Allow-Origin
        mockMvc.perform(get("/api/projects").header("Origin", "https://evil.example"))
                .andExpect(status().isForbidden())
                .andExpect(header().doesNotExist("Access-Control-Allow-Origin"));

        // Non-API unknown route is denied by default
        mockMvc.perform(get("/internal-check"))
                .andExpect(status().isUnauthorized());

        // Email > 320 chars returns 400 (not 500)
        var longEmail = "a".repeat(310) + "@example.com";
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + longEmail + "\",\"password\":\"password123\",\"displayName\":\"Long\"}"))
                .andExpect(status().isBadRequest());

        // Concurrent duplicate registration verification returns one 201 and one 409 (no 500)
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"race@example.com\",\"password\":\"password123\",\"displayName\":\"One\"}"))
                .andExpect(status().isAccepted());
        var raceCode = emailSender.lastCodeFor("race@example.com");

        var start = new CyclicBarrier(2);
        int firstReg;
        int secondReg;
        try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
            var r1 = executor.submit(() -> {
                start.await(5, TimeUnit.SECONDS);
                return mockMvc.perform(post("/api/auth/register/verify")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{\"email\":\"race@example.com\",\"code\":\"" + raceCode + "\"}"))
                        .andReturn().getResponse().getStatus();
            });
            var r2 = executor.submit(() -> {
                start.await(5, TimeUnit.SECONDS);
                return mockMvc.perform(post("/api/auth/register/verify")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{\"email\":\"RACE@example.com\",\"code\":\"" + raceCode + "\"}"))
                        .andReturn().getResponse().getStatus();
            });
            firstReg = r1.get(10, TimeUnit.SECONDS);
            secondReg = r2.get(10, TimeUnit.SECONDS);
        }
        assertEquals(201, Math.min(firstReg, secondReg));
        assertEquals(409, Math.max(firstReg, secondReg));
        assertEquals(0, pendingRegistrationRepository.count());

        // Valid JWT of deleted user returns 401 instead of 500
        var token = registerAndGetToken("ghost@example.com", "Ghost");
        userRepository.deleteAll();
        mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(token))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Project\",\"type\":\"Pet-проект\",\"description\":\"Desc\",\"skills\":[\"Dart\"],\"location\":\"Online\",\"maxMembers\":4}"))
                .andExpect(status().isUnauthorized());

        // Rate limit on /api/auth/login: 20 attempts -> 401, 21st -> 429
        authRateLimiter.reset();
        for (int i = 0; i < 20; i++) {
            mockMvc.perform(post("/api/auth/login")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"email\":\"nobody@example.com\",\"password\":\"wrong-password\"}"))
                    .andExpect(status().isUnauthorized());
        }
        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"nobody@example.com\",\"password\":\"wrong-password\"}"))
                .andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.message").value("Слишком много попыток. Попробуй позже."));
    }

    @Test
    void applicationTextLimitsMatchDatabase() throws Exception {
        var owner = registerAndGetToken("owner@example.com", "Owner");
        var applicant = registerAndGetToken("applicant@example.com", "Applicant");
        var project = createProject(owner, "Project");
        var boundary = "😀".repeat(255);
        var skillsBoundary = "😀".repeat(150);
        var request = objectMapper.createObjectNode().put("about", boundary)
                .put("skills", skillsBoundary).put("contacts", boundary);

        for (var field : java.util.List.of("about", "skills", "contacts")) {
            var invalid = request.deepCopy().put(field, request.get(field).asText() + "a");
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
                .andExpect(jsonPath("$.skills").value(skillsBoundary))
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

    private ResultActions endMembership(long application, String token, String action, String reason) throws Exception {
        return mockMvc.perform(post("/api/applications/" + application + "/" + action)
                .header("Authorization", bearer(token))
                .contentType(MediaType.APPLICATION_JSON)
                .content(objectMapper.createObjectNode().put("reason", reason).toString()));
    }

    private ResultActions notifications(String token) throws Exception {
        return mockMvc.perform(get("/api/users/me/notifications").header("Authorization", bearer(token)))
                .andExpect(status().isOk());
    }

    private long createProject(String token, String title) throws Exception {
        return createProject(token, title, 4);
    }

    private long createProject(String token, String title, int maxMembers) throws Exception {
        return idFrom(mockMvc.perform(post("/api/projects")
                        .header("Authorization", bearer(token))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"" + title + "\",\"type\":\"Pet-проект\",\"description\":\"Description\",\"skills\":[\"Dart\"],\"location\":\"Online\",\"maxMembers\":" + maxMembers + "}"))
                .andExpect(status().isCreated()).andReturn());
    }

    @Test
    void enforcesEmailVerificationCodeRulesCooldownAttemptsAndSmtpFailureRollback() throws Exception {
        // 1. Start registration -> 202, user cannot log in before verifying
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\",\"password\":\"password123\",\"displayName\":\"Иван\"}"))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.email").value("verify@example.com"));
        var firstCode = emailSender.lastCodeFor("verify@example.com");

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\",\"password\":\"password123\"}"))
                .andExpect(status().isUnauthorized());

        // 2. Immediate resend is blocked by cooldown (429)
        mockMvc.perform(post("/api/auth/register/resend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\"}"))
                .andExpect(status().isTooManyRequests());

        // 3. 4 wrong codes -> 400, 5th wrong code -> 429; even correct code blocked until resend
        var wrongCode = firstCode.equals("000000") ? "111111" : "000000";
        for (int i = 0; i < 4; i++) {
            mockMvc.perform(post("/api/auth/register/verify")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"email\":\"verify@example.com\",\"code\":\"" + wrongCode + "\"}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message").value("Неверный код подтверждения"));
        }
        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\",\"code\":\"" + wrongCode + "\"}"))
                .andExpect(status().isTooManyRequests());
        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\",\"code\":\"" + firstCode + "\"}"))
                .andExpect(status().isTooManyRequests());

        // 4. After cooldown elapses, resend issues a new code and resets attempts
        jdbcTemplate.update(
                "update pending_registrations set resend_available_at = current_timestamp - interval '5 seconds' where email = ?",
                "verify@example.com");
        mockMvc.perform(post("/api/auth/register/resend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\"}"))
                .andExpect(status().isAccepted());
        var secondCode = emailSender.lastCodeFor("verify@example.com");
        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"verify@example.com\",\"code\":\"" + secondCode + "\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.token").isNotEmpty())
                .andExpect(jsonPath("$.user.displayName").value("Иван"));

        // 5. Expired code is rejected on both verify and resend
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"expired@example.com\",\"password\":\"password123\",\"displayName\":\"Old\"}"))
                .andExpect(status().isAccepted());
        var expiredCode = emailSender.lastCodeFor("expired@example.com");
        jdbcTemplate.update(
                "update pending_registrations set expires_at = current_timestamp - interval '5 seconds' where email = ?",
                "expired@example.com");
        mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"expired@example.com\",\"code\":\"" + expiredCode + "\"}"))
                .andExpect(status().isBadRequest());
        mockMvc.perform(post("/api/auth/register/resend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"expired@example.com\"}"))
                .andExpect(status().isBadRequest());

        // 6. SMTP outage returns 503 and rolls back pending row so immediate retry works
        emailSender.failNextSend();
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"retry@example.com\",\"password\":\"password123\",\"displayName\":\"Retry\"}"))
                .andExpect(status().isServiceUnavailable());
        assertEquals(0, pendingRegistrationRepository.count());

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"retry@example.com\",\"password\":\"password123\",\"displayName\":\"Retry\"}"))
                .andExpect(status().isAccepted());
    }

    private String registerAndGetToken(String email, String displayName) throws Exception {
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"%s","password":"password123","displayName":"%s"}
                                """.formatted(email, displayName)))
                .andExpect(status().isAccepted());
        var code = emailSender.lastCodeFor(email);
        var result = mockMvc.perform(post("/api/auth/register/verify")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email":"%s","code":"%s"}
                                """.formatted(email, code)))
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
