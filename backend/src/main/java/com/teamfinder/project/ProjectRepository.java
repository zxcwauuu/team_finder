package com.teamfinder.project;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface ProjectRepository extends JpaRepository<ProjectEntity, Long> {
    @Query("select distinct p from ProjectEntity p left join fetch p.owner left join fetch p.skills order by p.createdAt desc, p.id desc")
    List<ProjectEntity> findAllWithDetails();

    @Query("select distinct p from ProjectEntity p left join fetch p.owner left join fetch p.skills where p.owner.id = :ownerId order by p.createdAt desc, p.id desc")
    List<ProjectEntity> findByOwnerIdWithDetails(@Param("ownerId") Long ownerId);

    @Query("select p from ProjectEntity p left join fetch p.owner left join fetch p.skills where p.id = :id")
    Optional<ProjectEntity> findByIdWithDetails(@Param("id") Long id);

    @Query("select p from ProjectEntity p left join fetch p.owner where p.id in :ids")
    List<ProjectEntity> findAllWithOwnerByIdIn(@Param("ids") Collection<Long> ids);

    @Query(value = "select * from projects where id = :id for update", nativeQuery = true)
    Optional<ProjectEntity> findLockedById(@Param("id") Long id);
}
