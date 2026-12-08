package com.ourspace.photo;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PhotoReactionRepository extends JpaRepository<PhotoReaction, PhotoReactionId> {
    List<PhotoReaction> findByIdPhotoIdIn(Collection<UUID> photoIds);
}
