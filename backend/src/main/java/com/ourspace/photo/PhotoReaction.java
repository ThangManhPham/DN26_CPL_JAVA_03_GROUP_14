package com.ourspace.photo;

import jakarta.persistence.Column;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "photo_reactions")
public class PhotoReaction {
    @EmbeddedId private PhotoReactionId id;
    @Column(name = "reaction_type", nullable = false, length = 10) private String reactionType;
    @Column(name = "created_at", nullable = false) private Instant createdAt;

    protected PhotoReaction() {}

    public PhotoReaction(UUID photoId, UUID userId, String reactionType) {
        this.id = new PhotoReactionId(photoId, userId);
        this.reactionType = reactionType;
        this.createdAt = Instant.now();
    }

    public UUID getPhotoId() { return id.getPhotoId(); }
    public UUID getUserId() { return id.getUserId(); }
    public String getReactionType() { return reactionType; }
    public Instant getCreatedAt() { return createdAt; }

    public void replace(String reactionType) {
        this.reactionType = reactionType;
        this.createdAt = Instant.now();
    }
}
