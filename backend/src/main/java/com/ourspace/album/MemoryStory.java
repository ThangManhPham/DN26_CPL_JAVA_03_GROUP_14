package com.ourspace.album;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "ai_memory_stories")
public class MemoryStory {
    @Id private UUID id;
    @Column(name = "couple_id", nullable = false) private UUID coupleId;
    @Column(name = "album_id", nullable = false) private UUID albumId;
    @Column(name = "requested_by", nullable = false) private UUID requestedBy;
    @Column(name = "story_text", nullable = false, length = 4000) private String storyText;
    @Column(nullable = false, length = 20) private String status;
    @Column(name = "created_at", nullable = false) private Instant createdAt;

    protected MemoryStory() {}

    public MemoryStory(UUID id, UUID coupleId, UUID albumId, UUID requestedBy, String storyText) {
        this.id = id;
        this.coupleId = coupleId;
        this.albumId = albumId;
        this.requestedBy = requestedBy;
        this.storyText = storyText;
        this.status = "DRAFT";
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getCoupleId() { return coupleId; }
    public UUID getAlbumId() { return albumId; }
    public UUID getRequestedBy() { return requestedBy; }
    public String getStoryText() { return storyText; }
    public String getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }

    public void rewrite(String storyText) {
        this.storyText = storyText;
    }
}
