package com.teamfinder.application;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;

import java.time.Instant;

@Entity
@Table(name = "applications")
public class ApplicationEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long projectId;
    private String applicant;
    private String about;
    private String skills;
    private String status;
    private String contacts;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "applicant_user_id")
    private com.teamfinder.user.UserEntity applicantUser;

    protected ApplicationEntity() {
    }

    public ApplicationEntity(Long projectId, String applicant, String about, String skills, String status) {
        this.projectId = projectId;
        this.applicant = applicant;
        this.about = about;
        this.skills = skills;
        this.status = status;
    }

    public ApplicationEntity(Long projectId, com.teamfinder.user.UserEntity applicantUser,
                             String about, String skills, String status) {
        this(projectId, applicantUser.getDisplayName(), about, skills, status);
        this.applicantUser = applicantUser;
    }

    public Long getId() { return id; }
    public Long getProjectId() { return projectId; }
    public String getApplicant() { return applicant; }
    public String getAbout() { return about; }
    public String getSkills() { return skills; }
    public String getStatus() { return status; }
    public com.teamfinder.user.UserEntity getApplicantUser() { return applicantUser; }
    public String getContacts() { return contacts; }
    public Instant getCreatedAt() { return createdAt; }
    public void setContacts(String contacts) { this.contacts = contacts; }
    public void setStatus(String status) { this.status = status; }
}
