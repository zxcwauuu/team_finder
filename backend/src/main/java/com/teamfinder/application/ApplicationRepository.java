package com.teamfinder.application;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface ApplicationRepository extends JpaRepository<ApplicationEntity, Long> {
    List<ApplicationEntity> findByApplicantUserId(Long userId);

    List<ApplicationEntity> findByProjectIdAndStatusOrderById(Long projectId, String status);

    boolean existsByProjectIdAndApplicantUserId(Long projectId, Long userId);

    @Query("select a.projectId from ApplicationEntity a where a.id = :id")
    Optional<Long> findProjectIdByApplicationId(@Param("id") Long id);

    @Query("select a from ApplicationEntity a, ProjectEntity p where a.projectId = p.id and p.owner.id = :ownerId")
    List<ApplicationEntity> findByProjectOwnerId(@Param("ownerId") Long ownerId);
}
