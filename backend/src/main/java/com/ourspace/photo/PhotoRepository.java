package com.ourspace.photo;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PhotoRepository extends JpaRepository<Photo, UUID> {
    Optional<Photo> findFirstByCoupleIdOrderByCreatedAtDesc(UUID coupleId);
    Optional<Photo> findBySenderIdAndClientRequestId(UUID senderId, UUID clientRequestId);
    List<Photo> findByCoupleIdOrderByCreatedAtDesc(UUID coupleId);

    @Query("""
            SELECT p FROM Photo p
            WHERE p.coupleId = :coupleId
              AND (:useCursor = false
                   OR p.createdAt < :createdAt
                   OR (p.createdAt = :createdAt AND p.id < :id))
            ORDER BY p.createdAt DESC, p.id DESC
            """)
    List<Photo> findTimeline(@Param("coupleId") UUID coupleId,
                             @Param("useCursor") boolean useCursor,
                             @Param("createdAt") Instant createdAt,
                             @Param("id") UUID id,
                             Pageable pageable);
}
