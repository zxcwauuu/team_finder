package com.teamfinder.user;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "users")
public class UserEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 320)
    private String email;

    @Column(name = "password_hash", nullable = false)
    private String passwordHash;

    @Column(name = "display_name", nullable = false)
    private String displayName;

    @Column(nullable = false, columnDefinition = "text")
    private String about;

    @Column(nullable = false, columnDefinition = "text")
    private String skills;

    @Column(nullable = false, length = 255)
    private String contacts = "";

    protected UserEntity() {
    }

    public UserEntity(String email, String passwordHash, String displayName) {
        this.email = email;
        this.passwordHash = passwordHash;
        this.displayName = displayName;
        this.about = "";
        this.skills = "";
        this.contacts = "";
    }

    public Long getId() { return id; }
    public String getEmail() { return email; }
    public String getPasswordHash() { return passwordHash; }
    public String getDisplayName() { return displayName; }
    public String getAbout() { return about; }
    public String getSkills() { return skills; }
    public String getContacts() { return contacts; }

    public String getEffectiveContacts() {
        return contacts == null || contacts.isBlank() ? email : contacts;
    }

    public void updateProfile(String displayName, String about, String skills, String contacts) {
        this.displayName = displayName;
        this.about = about;
        this.skills = skills;
        this.contacts = contacts;
    }
}
