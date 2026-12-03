package com.teamfinder.application;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface ApplicationRepository extends JpaRepository<ApplicationEntity, Long> {
    @Query("select a from ApplicationEntity a left join fetch a.applicantUser where a.applicantUser.id = :userId order by a.createdAt desc, a.id desc")
    List<ApplicationEntity> findByApplicantUserId(@Param("userId") Long userId);

    @Query("select a from ApplicationEntity a left join fetch a.applicantUser where a.projectId = :projectId and a.status = :status order by a.id")
    List<ApplicationEntity> findByProjectIdAndStatusOrderById(@Param("projectId") Long projectId, @Param("status") String status);

    boolean existsByProjectIdAndApplicantUserId(Long projectId, Long userId);

    boolean existsByProjectIdAndApplicantUserIdAndStatus(Long projectId, Long userId, String status);

    void deleteByProjectId(Long projectId);

    @Query("select a.projectId from ApplicationEntity a where a.id = :id")
    Optional<Long> findProjectIdByApplicationId(@Param("id") Long id);

    @Query("select a from ApplicationEntity a left join fetch a.applicantUser, ProjectEntity p where a.projectId = p.id and p.owner.id = :ownerId order by a.createdAt desc, a.id desc")
    List<ApplicationEntity> findByProjectOwnerId(@Param("ownerId") Long ownerId);
}
