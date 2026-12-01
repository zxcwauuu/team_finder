package com.teamfinder.project;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

public interface ProjectRepository extends JpaRepository<ProjectEntity, Long> {
    java.util.List<ProjectEntity> findByOwnerId(Long ownerId);

    @Query(value = "select * from projects where id = :id for update", nativeQuery = true)
    Optional<ProjectEntity> findLockedById(@Param("id") Long id);
}
