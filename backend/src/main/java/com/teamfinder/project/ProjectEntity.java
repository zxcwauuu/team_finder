package com.teamfinder.project;

import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "projects")
public class ProjectEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private String title;
    private String type;
    private String author;
    private int currentMembers;
    private int maxMembers;
    private String description;
    private String location;
    private String deadline;
    private String status;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_id")
    private com.teamfinder.user.UserEntity owner;

    @ElementCollection(fetch = FetchType.LAZY)
    @CollectionTable(name = "project_skills", joinColumns = @JoinColumn(name = "project_id"))
    private List<String> skills = new ArrayList<>();

    protected ProjectEntity() {
    }

    public ProjectEntity(String title, String type, String author, int currentMembers, int maxMembers,
                         String description, List<String> skills, String location, String deadline, String status) {
        this.title = title;
        this.type = type;
        this.author = author;
        this.currentMembers = currentMembers;
        this.maxMembers = maxMembers;
        this.description = description;
        this.skills = new ArrayList<>(skills);
        this.location = location;
        this.deadline = deadline;
        this.status = status;
    }

    public ProjectEntity(String title, String type, com.teamfinder.user.UserEntity owner,
                         int maxMembers, String description, List<String> skills,
                         String location, String deadline, String status) {
        this(title, type, owner.getDisplayName(), 1, maxMembers, description, skills,
                location, deadline, status);
        this.owner = owner;
    }

    public Long getId() { return id; }
    public String getTitle() { return title; }
    public String getType() { return type; }
    public String getAuthor() { return author; }
    public int getCurrentMembers() { return currentMembers; }
    public void setCurrentMembers(int currentMembers) { this.currentMembers = currentMembers; }
    public int getMaxMembers() { return maxMembers; }
    public boolean isFull() { return currentMembers >= maxMembers; }
    public boolean isClosed() { return "Закрыт".equals(status); }
    public String getDescription() { return description; }
    public List<String> getSkills() { return List.copyOf(skills); }
    public String getLocation() { return location; }
    public String getDeadline() { return deadline; }
    public String getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
    public void setStatus(String status) { this.status = status; }
    public com.teamfinder.user.UserEntity getOwner() { return owner; }

    public void updateDetails(String title, String type, int maxMembers, String description,
                              List<String> skills, String location, String deadline) {
        this.title = title;
        this.type = type;
        this.maxMembers = maxMembers;
        this.description = description;
        this.skills.clear();
        this.skills.addAll(skills);
        this.location = location;
        this.deadline = deadline;
    }
}
